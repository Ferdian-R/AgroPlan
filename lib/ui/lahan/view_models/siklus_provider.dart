import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:agroplan/data/repositories/siklus_repository.dart';
import 'package:agroplan/data/services/offline_manager.dart';
import 'package:agroplan/domain/models/lahan.dart';
import 'package:agroplan/domain/models/siklus_tanam.dart';

/// Provider pengelola state Siklus Tanam (Modul 1: FR-05 & FR-06).
/// Penjadwalan notifikasi pengingat rencana tanam dikelola otomatis oleh backend FCM.
class SiklusProvider extends ChangeNotifier {
  final SiklusRepository _repository;
  final OfflineManager? offline;

  List<SiklusTanam> _siklusList = [];
  bool _isLoading = false;
  bool _lastSavedOffline = false;
  String? _errorMessage;
  int _generation = 0;

  SiklusProvider({
    SiklusRepository? repository,
    this.offline,
    bool autoLoad = true,
  }) : _repository = repository ?? MockSiklusRepository() {
    offline?.addListener(notifyListeners);
    if (autoLoad) {
      loadDaftarSiklus();
    }
  }

  @override
  void dispose() {
    offline?.removeListener(notifyListeners);
    super.dispose();
  }

  void clearData() {
    _generation++;
    _siklusList = [];
    _isLoading = false;
    _lastSavedOffline = false;
    _errorMessage = null;
    notifyListeners();
  }

  List<SiklusTanam> get siklusList {
    final rows = offline?.rows ?? const <Map<String, Object?>>[];
    if (rows.isEmpty) return _siklusList;

    final serverIds = _siklusList.map((s) => s.idSiklus).toSet();
    final harvestedCycleIds = <int>{};
    final localCreated = <SiklusTanam>[];

    for (final row in rows) {
      final kind = row['kind'];
      final state = row['state'];
      if (state == 'archived' || state == 'removed') continue;
      if (kind == 'panen_baru' && state != 'synced') {
        try {
          final payload = jsonDecode(row['payload'] as String) as Map;
          if (payload['id_siklus'] is int) {
            harvestedCycleIds.add(payload['id_siklus'] as int);
          }
        } catch (_) {}
      } else if (kind == 'siklus_baru') {
        if (state == 'synced' && serverIds.contains(row['server_id'])) continue;
        try {
          final payload = Map<String, dynamic>.from(jsonDecode(row['payload'] as String) as Map);
          final serverId = row['server_id'];
          payload['id_siklus'] = state == 'synced' && serverId is int && serverId > 0
              ? serverId
              : -(row['local_id'] as int);
          payload['status_siklus'] = 'Berjalan';
          localCreated.add(SiklusTanam.fromJson(payload));
        } catch (_) {}
      }
    }

    final adjustedServer = harvestedCycleIds.isEmpty
        ? _siklusList
        : _siklusList.map((s) => harvestedCycleIds.contains(s.idSiklus)
            ? SiklusTanam(
                idSiklus: s.idSiklus,
                idLahan: s.idLahan,
                namaLahan: s.namaLahan,
                komoditas: s.komoditas,
                tanggalRencanaTanam: s.tanggalRencanaTanam,
                tanggalTanamAktual: s.tanggalTanamAktual,
                statusSiklus: 'Selesai',
                catatan: s.catatan,
                tanggalDibuat: s.tanggalDibuat,
              )
            : s).toList();

    return [...localCreated, ...adjustedServer];
  }

  bool get isLoading => _isLoading;
  bool get lastSavedOffline => _lastSavedOffline;
  String? get errorMessage => _errorMessage;

  /// Memuat seluruh daftar siklus tanam dari repository
  Future<void> loadDaftarSiklus() async {
    final generation = _generation;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final result = await _repository.getDaftarSiklus();
      if (generation != _generation) return;
      _siklusList = result;
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      if (generation != _generation) return;
      _isLoading = false;
      _errorMessage = 'Gagal memuat data siklus: $e';
      notifyListeners();
    }
  }

  /// Mendapatkan seluruh siklus aktif (status: 'Berjalan') pada suatu lahan
  List<SiklusTanam> getDaftarSiklusAktif(int idLahan) {
    return siklusList
        .where((s) => s.idLahan == idLahan && s.isBerjalan)
        .toList();
  }

  /// Mendapatkan siklus aktif pertama (status: 'Berjalan') pada suatu lahan (jika ada)
  SiklusTanam? getSiklusAktif(int idLahan) {
    try {
      return siklusList.firstWhere(
        (s) => s.idLahan == idLahan && s.isBerjalan,
      );
    } catch (_) {
      return null;
    }
  }

  /// Mendapatkan seluruh riwayat siklus tanam pada suatu lahan
  List<SiklusTanam> getSiklusByLahan(int idLahan) {
    return siklusList.where((s) => s.idLahan == idLahan).toList();
  }

  /// Mendapatkan siklus tanam berdasarkan id siklus
  SiklusTanam? getSiklusById(int idSiklus) {
    try {
      return siklusList.firstWhere((s) => s.idSiklus == idSiklus);
    } catch (_) {
      return null;
    }
  }

  /// Menambahkan siklus tanam baru untuk suatu lahan (FR-05).
  Future<bool> tambahSiklus({
    required SiklusTanam siklus,
    Lahan? lahan,
    Future<bool> Function(Lahan)? updateLahan,
    void Function({
      required Lahan lahan,
      required String komoditas,
      required DateTime tanggalTanam,
    })?
    buatJadwal,
  }) async {
    _isLoading = true;
    _lastSavedOffline = false;
    _errorMessage = null;
    notifyListeners();

    if (siklus.idLahan < 0) {
      _isLoading = false;
      _errorMessage =
          'Lahan ini masih menunggu dikirim ke server. Hubungkan internet terlebih dahulu sebelum memulai siklus tanam.';
      notifyListeners();
      return false;
    }

    try {
      if (offline != null) {
        final syncedNow = await offline!.addSiklusCreate({
          'id_lahan': siklus.idLahan,
          'nama_lahan': siklus.namaLahan,
          'komoditas': siklus.komoditas,
          'tanggal_rencana_tanam': siklus.tanggalRencanaTanam.toIso8601String().split('T')[0],
          if (siklus.tanggalTanamAktual != null)
            'tanggal_tanam_aktual': siklus.tanggalTanamAktual!.toIso8601String().split('T')[0],
          if (siklus.catatan != null && siklus.catatan!.isNotEmpty) 'catatan': siklus.catatan,
        });
        _lastSavedOffline = !syncedNow;
        if (syncedNow) {
          await loadDaftarSiklus();
          _updateKomoditasLahan(siklus, lahan, updateLahan);
          if (buatJadwal != null && lahan != null) {
            buatJadwal(
              lahan: lahan,
              komoditas: siklus.komoditas,
              tanggalTanam: siklus.tanggalRencanaTanam,
            );
          }
        } else {
          _isLoading = false;
          notifyListeners();
        }
        return true;
      }

      final success = await _repository.tambahSiklus(siklus);
      if (success) {
        await loadDaftarSiklus();
        _updateKomoditasLahan(siklus, lahan, updateLahan);
        if (buatJadwal != null && lahan != null) {
          buatJadwal(
            lahan: lahan,
            komoditas: siklus.komoditas,
            tanggalTanam: siklus.tanggalRencanaTanam,
          );
        }
      }
      return success;
    } catch (e) {
      _isLoading = false;
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  void _updateKomoditasLahan(
    SiklusTanam siklus,
    Lahan? lahan,
    Future<bool> Function(Lahan)? updateLahan,
  ) {
    if (lahan == null || updateLahan == null) return;
    try {
      String komoditasBaru = siklus.komoditas;
      if (lahan.komoditasUtama.isNotEmpty && lahan.komoditasUtama != 'Belum Ditanami') {
        final list = lahan.komoditasUtama
            .split(',')
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList();
        if (!list.contains(siklus.komoditas)) {
          list.add(siklus.komoditas);
          komoditasBaru = list.join(', ');
        } else {
          komoditasBaru = lahan.komoditasUtama;
        }
      }
      updateLahan(lahan.copyWith(komoditasUtama: komoditasBaru));
    } catch (_) {}
  }

  /// Menandai siklus tanam sebagai 'Selesai' (FR-18)
  Future<bool> selesaikanSiklus(int idSiklus) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final success = await _repository.updateStatusSiklus(idSiklus, 'Selesai');
      if (success) {
        await loadDaftarSiklus();
      }
      return success;
    } catch (e) {
      _isLoading = false;
      _errorMessage = 'Gagal menyelesaikan siklus: $e';
      notifyListeners();
      return false;
    }
  }

  /// Memperbarui tanggal tanam pada siklus aktif dan menyesuaikan jadwal perawatan belum selesai (FR-13).
  Future<bool> updateTanggalTanam({
    required int idSiklus,
    required int idLahan,
    required DateTime tanggalBaru,
    void Function({
      required int idLahan,
      required DateTime tanggalTanamBaru,
      String? komoditas,
    })?
    sesuaikanJadwal,
    String? komoditas,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final success = await _repository.updateTanggalTanam(
        idSiklus,
        tanggalBaru,
      );
      if (success) {
        await loadDaftarSiklus();
        if (sesuaikanJadwal != null) {
          sesuaikanJadwal(
            idLahan: idLahan,
            tanggalTanamBaru: tanggalBaru,
            komoditas: komoditas,
          );
        }
      }
      return success;
    } catch (e) {
      _isLoading = false;
      _errorMessage = 'Gagal memperbarui tanggal tanam: $e';
      notifyListeners();
      return false;
    }
  }

  Future<void> batalkanPengingatUntukLahan(int idLahan) async {}
}
