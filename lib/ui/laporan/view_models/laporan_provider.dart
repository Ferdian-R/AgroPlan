import 'dart:async';
import 'package:flutter/material.dart';
import 'package:agroplan/data/repositories/laporan_repository.dart';
import 'package:agroplan/domain/models/laporan_kondisi.dart';
import 'package:agroplan/data/services/offline_manager.dart';
import 'package:agroplan/data/services/photo_cache_service.dart';
import 'dart:convert';

/// Provider pengelola state Laporan Kondisi Lahan

class LaporanProvider extends ChangeNotifier {
  final LaporanRepository _repository;
  final OfflineManager? offline;

  List<LaporanKondisi> _laporanList = [];
  bool _isLoading = false;
  bool _lastSavedOffline = false;
  String? _errorMessage;
  int _generation = 0;
  bool _disposed = false;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  LaporanProvider({LaporanRepository? repository, this.offline, bool autoLoad = true})
      : _repository = repository ?? MockLaporanRepository() {
    offline?.addListener(_onOfflineChanged);
    if (autoLoad) {
      loadDaftarLaporan();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    offline?.removeListener(_onOfflineChanged);
    super.dispose();
  }

  void _onOfflineChanged() {
    _notify();
    final serverIds = _laporanList.map((item) => item.id).toSet();
    final hasNewlySynced = (offline?.rows ?? const <Map<String, Object?>>[]).any(
      (row) =>
          row['kind'] == 'laporan' &&
          row['state'] == 'synced' &&
          row['server_id'] is int &&
          !serverIds.contains(row['server_id']),
    );
    if (hasNewlySynced && !_isLoading) {
      unawaited(loadDaftarLaporan());
    }
  }

  void clearData() {
    _generation++;
    _laporanList = [];
    _isLoading = false;
    _errorMessage = null;
    _notify();
  }

  List<LaporanKondisi> get laporanList {
    final serverIds = _laporanList.map((item) => item.id).toSet();
    final local = <LaporanKondisi>[];
    for (final row in offline?.rows ?? <Map<String, Object?>>[]) {
      if (row['kind'] != 'laporan' || row['state'] == 'archived' || row['state'] == 'removed' || (row['state'] == 'synced' && serverIds.contains(row['server_id']))) continue;
      try {
        final data = Map<String, dynamic>.from(jsonDecode(row['payload'] as String) as Map);
        final serverId = row['server_id'];
        data['id'] = (row['state'] == 'synced' && serverId is int && serverId > 0)
            ? serverId
            : -(row['local_id'] as int);
        data['foto_url'] = row['photo_path'];
        local.add(LaporanKondisi.fromJson(data));
      } catch (_) { /* Data rusak tidak boleh menghentikan daftar server. */ }
    }
    return [...local, ..._laporanList];
  }

  String? statusLokal(int id) {
    if (id >= 0) return null;
    for (final row in offline?.rows ?? <Map<String, Object?>>[]) {
      if (row['kind'] == 'laporan' && row['local_id'] == -id) return row['state'] as String?;
    }
    return null;
  }
  bool get isLoading => _isLoading;
  bool get lastSavedOffline => _lastSavedOffline;
  String? get errorMessage => _errorMessage;

  /// Jumlah laporan dengan kondisi bermasalah
  int get jumlahBermasalah =>
      _laporanList.where((item) => item.isBermasalah).length;

  /// Jumlah laporan yang melampirkan foto bukti
  int get jumlahDenganFoto =>
      _laporanList.where((item) => item.hasFoto).length;

  /// Filter daftar laporan berdasarkan jenis kondisi dan opsional siklus tanam (FR-09)
  List<LaporanKondisi> filterByJenisKondisi(String jenis, {int? idSiklus}) {
    Iterable<LaporanKondisi> items = laporanList;
    if (idSiklus != null) {
      items = items.where((item) => item.idSiklus == idSiklus);
    }
    if (jenis == 'Semua') return items.toList();
    return items
        .where((item) => item.jenisKondisi.toLowerCase() == jenis.toLowerCase())
        .toList();
  }

  /// Memuat riwayat laporan kondisi dari repository
  Future<void> loadDaftarLaporan() async {
    final generation = _generation;
    _isLoading = true;
    _errorMessage = null;
    _notify();

    try {
      final result = await _repository.getDaftarLaporan();
      if (generation != _generation) return;
      _laporanList = result;
      _isLoading = false;
      _notify();
      unawaited(PhotoCacheService.instance.prefetchUrls(result.map((l) => l.fotoUrl)));
    } catch (e) {
      if (generation != _generation) return;
      _isLoading = false;
      _errorMessage = 'Gagal memuat riwayat laporan: $e';
      _notify();
    }
  }

  /// Menambahkan laporan kondisi baru 
  Future<bool> tambahLaporan(LaporanKondisi laporan) async {
    _isLoading = true;
    _lastSavedOffline = false;
    _notify();

    try {
      if (offline != null) {
        if (laporan.idSiklus == null) throw StateError('Pilih siklus tanam.');
        final syncedNow = await offline!.addReport({
          'id_lahan': laporan.idLahan, 'id_siklus': laporan.idSiklus,
          'nama_lahan': laporan.namaLahan,
          'tanggal_lapor': laporan.tanggalLapor.toIso8601String().split('T')[0],
          'jenis_kondisi': laporan.jenisKondisi,
          'tingkat_keparahan': laporan.tingkatKeparahan, 'catatan': laporan.catatan,
        }, laporan.fotoUrl);
        _lastSavedOffline = !syncedNow;
        if (syncedNow) {
          await loadDaftarLaporan();
        } else {
          _isLoading = false;
          _notify();
        }
        return true;
      }
      final success = await _repository.tambahLaporan(laporan);
      if (success) {
        await loadDaftarLaporan();
      }
      return success;
    } catch (e) {
      _isLoading = false;
      _errorMessage = 'Gagal menambahkan laporan: $e';
      _notify();
      return false;
    }
  }

  /// Memperbarui laporan kondisi yang ada 
  Future<bool> updateLaporan(LaporanKondisi laporan) async {
    _isLoading = true;
    _notify();

    try {
      final success = await _repository.updateLaporan(laporan);
      if (success) {
        await loadDaftarLaporan();
      }
      return success;
    } catch (e) {
      _isLoading = false;
      _errorMessage = 'Gagal memperbarui laporan: $e';
      _notify();
      return false;
    }
  }

  /// Menghapus laporan kondisi (FR-11)
  Future<bool> hapusLaporan(int id) async {
    _isLoading = true;
    _notify();

    try {
      final success = await _repository.hapusLaporan(id);
      if (success) {
        await offline?.archiveDeleted(kind: 'laporan', serverId: id);
        await loadDaftarLaporan();
      }
      return success;
    } catch (e) {
      _isLoading = false;
      _errorMessage = 'Gagal menghapus laporan: $e';
      _notify();
      return false;
    }
  }

  /// Mendapatkan riwayat laporan untuk satu lahan spesifik
  List<LaporanKondisi> getLaporanByLahan(int idLahan) {
    return _laporanList.where((item) => item.idLahan == idLahan).toList();
  }
}
