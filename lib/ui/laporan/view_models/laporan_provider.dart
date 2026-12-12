import 'package:flutter/material.dart';
import 'package:agroplan/data/repositories/laporan_repository.dart';
import 'package:agroplan/domain/models/laporan_kondisi.dart';

/// Provider pengelola state Laporan Kondisi Lahan

class LaporanProvider extends ChangeNotifier {
  final LaporanRepository _repository;

  List<LaporanKondisi> _laporanList = [];
  bool _isLoading = false;
  String? _errorMessage;
  int _generation = 0;

  LaporanProvider({LaporanRepository? repository, bool autoLoad = true})
      : _repository = repository ?? MockLaporanRepository() {
    if (autoLoad) {
      loadDaftarLaporan();
    }
  }

  void clearData() {
    _generation++;
    _laporanList = [];
    _isLoading = false;
    _errorMessage = null;
    notifyListeners();
  }

  List<LaporanKondisi> get laporanList => _laporanList;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  /// Jumlah laporan dengan kondisi bermasalah
  int get jumlahBermasalah =>
      _laporanList.where((item) => item.isBermasalah).length;

  /// Jumlah laporan yang melampirkan foto bukti
  int get jumlahDenganFoto =>
      _laporanList.where((item) => item.hasFoto).length;

  /// Filter daftar laporan berdasarkan jenis kondisi dan opsional siklus tanam (FR-09)
  List<LaporanKondisi> filterByJenisKondisi(String jenis, {int? idSiklus}) {
    Iterable<LaporanKondisi> items = _laporanList;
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
    notifyListeners();

    try {
      final result = await _repository.getDaftarLaporan();
      if (generation != _generation) return;
      _laporanList = result;
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      if (generation != _generation) return;
      _isLoading = false;
      _errorMessage = 'Gagal memuat riwayat laporan: $e';
      notifyListeners();
    }
  }

  /// Menambahkan laporan kondisi baru 
  Future<bool> tambahLaporan(LaporanKondisi laporan) async {
    _isLoading = true;
    notifyListeners();

    try {
      final success = await _repository.tambahLaporan(laporan);
      if (success) {
        await loadDaftarLaporan();
      }
      return success;
    } catch (e) {
      _isLoading = false;
      _errorMessage = 'Gagal menambahkan laporan: $e';
      notifyListeners();
      return false;
    }
  }

  /// Memperbarui laporan kondisi yang ada 
  Future<bool> updateLaporan(LaporanKondisi laporan) async {
    _isLoading = true;
    notifyListeners();

    try {
      final success = await _repository.updateLaporan(laporan);
      if (success) {
        await loadDaftarLaporan();
      }
      return success;
    } catch (e) {
      _isLoading = false;
      _errorMessage = 'Gagal memperbarui laporan: $e';
      notifyListeners();
      return false;
    }
  }

  /// Menghapus laporan kondisi (FR-11)
  Future<bool> hapusLaporan(int id) async {
    _isLoading = true;
    notifyListeners();

    try {
      final success = await _repository.hapusLaporan(id);
      if (success) {
        await loadDaftarLaporan();
      }
      return success;
    } catch (e) {
      _isLoading = false;
      _errorMessage = 'Gagal menghapus laporan: $e';
      notifyListeners();
      return false;
    }
  }

  /// Mendapatkan riwayat laporan untuk satu lahan spesifik
  List<LaporanKondisi> getLaporanByLahan(int idLahan) {
    return _laporanList.where((item) => item.idLahan == idLahan).toList();
  }
}
