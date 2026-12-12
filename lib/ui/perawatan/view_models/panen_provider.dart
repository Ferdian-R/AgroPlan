import 'package:flutter/material.dart';
import 'package:agroplan/data/repositories/panen_repository.dart';
import 'package:agroplan/domain/models/riwayat_panen.dart';
import 'package:agroplan/data/referensi_komoditas.dart';

/// Provider pengelola state Pencatatan & Riwayat Hasil Panen (Modul 3: FR-17 & FR-18).
class PanenProvider extends ChangeNotifier {
  /// Menghitung estimasi panen (ton) sesuai PRD 2.5.2.
  /// Mengembalikan null jika komoditas tidak ditemukan/belum tervalidasi atau luas tidak valid.
  static double? estimasiPanen(String? komoditas, double? luas) {
    if (komoditas == null || luas == null || luas <= 0) return null;
    final ref = DataReferensi.cariKomoditas(komoditas);
    if (ref == null) return null;
    return luas * ref.produktivitas;
  }

  final PanenRepository _repository;

  List<RiwayatPanen> _riwayatList = [];
  bool _isLoading = false;
  String? _errorMessage;
  int _generation = 0;
  int _idCounter = 10;

  PanenProvider({PanenRepository? repository, bool autoLoad = true})
    : _repository = repository ?? MockPanenRepository() {
    if (autoLoad) {
      loadRiwayatPanen();
    }
  }

  void clearData() {
    _generation++;
    _riwayatList = [];
    _isLoading = false;
    _errorMessage = null;
    notifyListeners();
  }

  List<RiwayatPanen> get riwayatList => List.unmodifiable(_riwayatList);
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  /// Total tonase panen aktual yang telah dicatat
  double get totalHasilTon =>
      _riwayatList.fold(0.0, (acc, item) => acc + item.jumlahHasilTon);

  /// Total jumlah catatan panen yang tersimpan
  int get totalPanenCount => _riwayatList.length;

  /// Memuat daftar riwayat panen dari repository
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
    _errorMessage = null;
    notifyListeners();

    try {
      _idCounter++;
      final withId = panen.copyWith(idPanen: _idCounter);

      final success = await _repository.tambahCatatanPanen(withId);
      if (success) {
        await loadRiwayatPanen();

        // PRD FR-18: Mengubah status siklus tanam menjadi 'Selesai'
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

  /// Mengambil riwayat panen berdasarkan ID Lahan
  List<RiwayatPanen> getRiwayatByLahan(int idLahan) {
    return _riwayatList.where((p) => p.idLahan == idLahan).toList();
  }

  /// Mengambil riwayat panen berdasarkan ID Siklus
  RiwayatPanen? getRiwayatBySiklus(int idSiklus) {
    try {
      return _riwayatList.firstWhere((p) => p.idSiklus == idSiklus);
    } catch (_) {
      return null;
    }
  }
}
