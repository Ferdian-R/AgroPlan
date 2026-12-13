import 'package:flutter/material.dart';
import 'package:agroplan/data/repositories/lahan_repository.dart';
import 'package:agroplan/domain/models/lahan.dart';
import 'package:agroplan/data/services/lahan_cache.dart';
import 'package:agroplan/data/repositories/api_lahan_repository.dart';

/// Provider pengelola state Lahan (Modul 1: Manajemen Lahan & Siklus Tanam).
/// Memisahkan logika pengambilan data dari UI HomeScreen.
class LahanProvider extends ChangeNotifier {
  final LahanRepository _repository;
  final LahanCache? cache;
  String? _cacheAccount;
  bool _usingCache = false;
  int _requestId = 0;
  Future<void> _pendingCacheWrite = Future.value();

  List<Lahan> _lahanList = [];
  bool _isLoading = false;
  String? _errorMessage;
  int _generation = 0;

  LahanProvider({LahanRepository? repository, this.cache, bool autoLoad = true})
      : _repository = repository ?? MockLahanRepository() {
    if (autoLoad) {
      loadDaftarLahan();
    }
  }

  void clearData() {
    _generation++;
    _requestId++;
    _cacheAccount = null;
    _usingCache = false;
    _lahanList = [];
    _isLoading = false;
    _errorMessage = null;
    notifyListeners();
  }

  List<Lahan> get lahanList => _lahanList;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  bool get usingCache => _usingCache;

  /// Called only after the server has authenticated the current user.
  void setCacheAccount(String? account) {
    if (_cacheAccount == account) return;
    clearData();
    _cacheAccount = account;
  }

  /// Memuat daftar lahan dari repository
  Future<void> loadDaftarLahan() async {
    final generation = _generation;
    final requestId = ++_requestId;
    final account = _cacheAccount;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    if (account != null && cache != null && _lahanList.isEmpty) {
      try {
        final cached = await cache!.read(account);
        if (generation != _generation || requestId != _requestId) return;
        if (cached != null) {
          _lahanList = cached;
          _usingCache = true;
          notifyListeners();
        }
      } catch (_) {
        // Kegagalan cache tidak boleh menghalangi permintaan ke server.
      }
    }
    if (generation != _generation || requestId != _requestId) return;

    try {
      final result = await _repository.getDaftarLahan();
      if (generation != _generation || requestId != _requestId) return;
      _lahanList = result;
      _usingCache = false;
      _isLoading = false;
      if (account != null && cache != null) {
        _pendingCacheWrite = _pendingCacheWrite.then((_) async {
          if (generation == _generation && requestId == _requestId) {
            await cache!.write(account, result);
          }
        }).catchError((_) {});
      }
      notifyListeners();
      await _pendingCacheWrite;
    } catch (e) {
      if (generation != _generation || requestId != _requestId) return;
      _isLoading = false;
      if (e is LahanSessionException) {
        _lahanList = [];
        _usingCache = false;
        if (account != null && cache != null) {
          await _pendingCacheWrite;
          try { await cache!.remove(account); } catch (_) { /* cache is optional */ }
          if (generation != _generation || requestId != _requestId) return;
        }
      } else if (_lahanList.isNotEmpty) {
        _usingCache = true;
      }
      _errorMessage = 'Gagal memuat data lahan: ${e.toString()}';
      notifyListeners();
    }
  }

  /// Helper terpusat untuk operasi data (tambah/update/hapus) agar alur loading,
  /// refresh data, dan penanganan error tidak berulang.
  Future<bool> _kelolaAksi(
    Future<bool> Function() aksi,
    String pesanError,
  ) async {
    final generation = _generation;
    ++_requestId;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final account = _cacheAccount;
      final success = await aksi();
      if (generation != _generation) return success;
      if (success) {
        // Jangan tampilkan snapshot lama setelah perubahan berhasil di server.
        if (account != null && cache != null) {
          await _pendingCacheWrite;
          try { await cache!.remove(account); } catch (_) { /* cache is optional */ }
          if (generation != _generation) return success;
        }
        _lahanList = [];
        _usingCache = false;
        await loadDaftarLahan();
      } else {
        _isLoading = false;
        notifyListeners();
      }
      return success;
    } catch (e) {
      if (generation != _generation) return false;
      _isLoading = false;
      _errorMessage = '$pesanError: ${e.toString().replaceFirst('Exception: ', '')}';
      notifyListeners();
      return false;
    }
  }

  /// Menambahkan lahan baru (FR-01)
  Future<bool> tambahLahan(Lahan lahan) =>
      _kelolaAksi(() => _repository.tambahLahan(lahan), 'Gagal menambah lahan');

  /// Memperbarui data lahan (FR-02)
  Future<bool> updateLahan(Lahan lahan) =>
      _kelolaAksi(() => _repository.updateLahan(lahan), 'Gagal memperbarui lahan');

  /// Menghapus data lahan (FR-03)
  Future<bool> hapusLahan(int idLahan) =>
      _kelolaAksi(() => _repository.hapusLahan(idLahan), 'Gagal menghapus lahan');
}
