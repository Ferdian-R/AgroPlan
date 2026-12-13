import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:agroplan/data/repositories/panen_repository.dart';
import 'package:agroplan/data/services/offline_manager.dart';
import 'package:agroplan/domain/models/riwayat_panen.dart';
import 'package:agroplan/data/referensi_komoditas.dart';

/// Provider pengelola state Pencatatan & Riwayat Hasil Panen (Modul 3: FR-17 & FR-18).
class PanenProvider extends ChangeNotifier {
  static double? estimasiPanen(String? komoditas, double? luas) {
    if (komoditas == null || luas == null || luas <= 0) return null;
    final ref = DataReferensi.cariKomoditas(komoditas);
    if (ref == null) return null;
    return luas * ref.produktivitas;
  }

  final PanenRepository _repository;
  final OfflineManager? offline;

  List<RiwayatPanen> _riwayatList = [];
  bool _isLoading = false;
  bool _lastSavedOffline = false;
  String? _errorMessage;
  int _generation = 0;
  int _idCounter = 10;

  PanenProvider({
    PanenRepository? repository,
    this.offline,
    bool autoLoad = true,
  }) : _repository = repository ?? MockPanenRepository() {
    offline?.addListener(notifyListeners);
    if (autoLoad) {
      loadRiwayatPanen();
    }
  }

  @override
  void dispose() {
    offline?.removeListener(notifyListeners);
    super.dispose();
  }

  void clearData() {
    _generation++;
    _riwayatList = [];
    _isLoading = false;
    _lastSavedOffline = false;
    _errorMessage = null;
    notifyListeners();
  }

  List<RiwayatPanen> get riwayatList {
    final rows = offline?.rows ?? const <Map<String, Object?>>[];
    if (rows.isEmpty) return List.unmodifiable(_riwayatList);

    final serverIds = _riwayatList.map((p) => p.idPanen).toSet();
    final local = <RiwayatPanen>[];
    for (final row in rows) {
      if (row['kind'] != 'panen_baru' || row['state'] == 'archived' || row['state'] == 'removed') continue;
      if (row['state'] == 'synced' && serverIds.contains(row['server_id'])) continue;
      try {
        final data = Map<String, dynamic>.from(jsonDecode(row['payload'] as String) as Map);
        data['id_panen'] = -(row['local_id'] as int);
        data['tanggal_dibuat'] ??= row['created_at']?.toString() ?? DateTime.now().toIso8601String();
        local.add(RiwayatPanen.fromJson(data));
      } catch (_) {}
    }
    return List.unmodifiable([...local, ..._riwayatList]);
  }

  bool get isLoading => _isLoading;
  bool get lastSavedOffline => _lastSavedOffline;
  String? get errorMessage => _errorMessage;

  double get totalHasilTon =>
      riwayatList.fold(0.0, (acc, item) => acc + item.jumlahHasilTon);

  int get totalPanenCount => riwayatList.length;

  Future<void> loadRiwayatPanen() async {
    final generation = _generation;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final list = await _repository.getRiwayatPanen();
      if (generation != _generation) return;
      _riwayatList = List<RiwayatPanen>.from(list);
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      if (generation != _generation) return;
      _isLoading = false;
      _errorMessage = 'Gagal memuat riwayat panen: $e';
      notifyListeners();
    }
  }

  /// FR-17 & FR-18: Tambah catatan panen baru dan selesaikan siklus tanam terkait
  Future<bool> catatPanen({
    required RiwayatPanen panen,
    required Future<bool> Function(int) selesaikanSiklus,
  }) async {
    _isLoading = true;
    _lastSavedOffline = false;
    _errorMessage = null;
    notifyListeners();

    if (panen.idSiklus < 0) {
      _isLoading = false;
      _errorMessage =
          'Siklus tanam ini masih menunggu dikirim ke server. Hubungkan internet terlebih dahulu sebelum mencatat hasil panen.';
      notifyListeners();
      return false;
    }

    try {
      if (offline != null) {
        final syncedNow = await offline!.addPanenCreate({
          'id_siklus': panen.idSiklus,
          'id_lahan': panen.idLahan,
          'nama_lahan': panen.namaLahan,
          'komoditas': panen.komoditas,
          'luas_lahan': panen.luasLahan,
          'tanggal_panen': panen.tanggalPanen.toIso8601String().split('T')[0],
          'jumlah_hasil_ton': panen.jumlahHasilTon,
          'estimasi_hasil_ton': panen.estimasiHasilTon,
          if (panen.catatan != null && panen.catatan!.isNotEmpty) 'catatan': panen.catatan,
        });
        _lastSavedOffline = !syncedNow;
        if (syncedNow) {
          await loadRiwayatPanen();
          await selesaikanSiklus(panen.idSiklus);
        }
        _isLoading = false;
        notifyListeners();
        return true;
      }

      _idCounter++;
      final withId = panen.copyWith(idPanen: _idCounter);

      final success = await _repository.tambahCatatanPanen(withId);
      if (success) {
        await loadRiwayatPanen();
        await selesaikanSiklus(panen.idSiklus);
        _isLoading = false;
        notifyListeners();
        return true;
      }
      _isLoading = false;
      notifyListeners();
      return false;
    } catch (e) {
      _isLoading = false;
      _errorMessage = 'Gagal mencatat panen: $e';
      notifyListeners();
      return false;
    }
  }

  List<RiwayatPanen> getRiwayatByLahan(int idLahan) {
    return riwayatList.where((p) => p.idLahan == idLahan).toList();
  }

  RiwayatPanen? getRiwayatBySiklus(int idSiklus) {
    try {
      return riwayatList.firstWhere((p) => p.idSiklus == idSiklus);
    } catch (_) {
      return null;
    }
  }
}
