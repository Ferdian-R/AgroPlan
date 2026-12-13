import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:agroplan/data/repositories/lahan_repository.dart';
import 'package:agroplan/domain/models/lahan.dart';
import 'package:agroplan/data/services/lahan_cache.dart';
import 'package:agroplan/data/services/offline_manager.dart';
import 'package:agroplan/data/services/photo_cache_service.dart';
import 'package:agroplan/data/repositories/api_lahan_repository.dart';

/// Provider pengelola state Lahan (Modul 1: Manajemen Lahan & Siklus Tanam).
/// Memisahkan logika pengambilan data dari UI HomeScreen.
class LahanProvider extends ChangeNotifier {
  final LahanRepository _repository;
  final LahanCache? cache;
  final OfflineManager? offline;
  String? _cacheAccount;
  bool _usingCache = false;
  bool _lastSavedOffline = false;
  int _requestId = 0;
  Future<void> _pendingCacheWrite = Future.value();

  List<Lahan> _lahanList = [];
  bool _isLoading = false;
  String? _errorMessage;
  int _generation = 0;

  LahanProvider({
    LahanRepository? repository,
    this.cache,
    this.offline,
    bool autoLoad = true,
  }) : _repository = repository ?? MockLahanRepository() {
    offline?.addListener(notifyListeners);
    if (autoLoad) {
      loadDaftarLahan();
    }
  }

  @override
  void dispose() {
    offline?.removeListener(notifyListeners);
    super.dispose();
  }

  void clearData() {
    _generation++;
    _requestId++;
    _cacheAccount = null;
    _usingCache = false;
    _lastSavedOffline = false;
    _lahanList = [];
    _isLoading = false;
    _errorMessage = null;
    notifyListeners();
  }

  List<Lahan> get lahanList {
    final items = _lahanList.toList();
    final rows = offline?.rows ?? const <Map<String, Object?>>[];
    if (rows.isEmpty) return items;

    final serverIds = items.map((l) => l.idLahan).toSet();
    final localCreated = <Lahan>[];

    for (final row in rows) {
      final kind = row['kind'];
      final state = row['state'];
      if (state == 'archived' || state == 'removed') continue;

      if (kind == 'lahan_baru') {
        if (state == 'synced' && serverIds.contains(row['server_id'])) continue;
        try {
          final payload = Map<String, dynamic>.from(jsonDecode(row['payload'] as String) as Map);
          final serverId = row['server_id'];
          payload['id_lahan'] = state == 'synced' && serverId is int && serverId > 0
              ? serverId
              : -(row['local_id'] as int);
          payload['foto_url'] = row['photo_path'];
          localCreated.add(Lahan.fromJson(payload));
        } catch (_) {}
      } else if (kind == 'lahan_edit' && state != 'synced') {
        try {
          final payload = jsonDecode(row['payload'] as String) as Map;
          final targetId = payload['id_lahan'];
          final idx = items.indexWhere((l) => l.idLahan == targetId);
          if (idx >= 0 && payload['perubahan'] is Map) {
            final change = payload['perubahan'] as Map;
            items[idx] = items[idx].copyWith(
              namaLahan: change['nama_lahan']?.toString(),
              lokasi: change['lokasi']?.toString(),
              luasLahan: change['luas_lahan'] is num
                  ? (change['luas_lahan'] as num).toDouble()
                  : double.tryParse(change['luas_lahan']?.toString() ?? ''),
            );
          }
        } catch (_) {}
      }
    }

    return [...localCreated, ...items];
  }

  bool get isLoading => _isLoading;
  bool get lastSavedOffline => _lastSavedOffline;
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
      unawaited(PhotoCacheService.instance.prefetchUrls(result.map((l) => l.fotoUrl)));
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
        _errorMessage ??= pesanError;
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
  Future<bool> tambahLahan(Lahan lahan) async {
    _lastSavedOffline = false;
    if (offline != null) {
      _isLoading = true;
      _errorMessage = null;
      notifyListeners();
      try {
        final syncedNow = await offline!.addLahanCreate({
          'nama_lahan': lahan.namaLahan,
          'lokasi': lahan.lokasi ?? 'Lokasi belum diatur',
          'luas_lahan': lahan.luasLahan,
          'jenis_tanah': 'Aluvial',
          'komoditas_utama': lahan.komoditasUtama,
        }, lahan.fotoUrl);
        _lastSavedOffline = !syncedNow;
        if (syncedNow) {
          await loadDaftarLahan();
        } else {
          _isLoading = false;
          notifyListeners();
        }
        return true;
      } catch (e) {
        _isLoading = false;
        _errorMessage = 'Gagal menambah lahan: ${e.toString().replaceFirst('Exception: ', '')}';
        notifyListeners();
        return false;
      }
    }
    return _kelolaAksi(() => _repository.tambahLahan(lahan), 'Gagal menambah lahan');
  }

  /// Memperbarui data lahan (FR-02)
  Future<bool> updateLahan(Lahan lahan) async {
    _lastSavedOffline = false;
    if (lahan.idLahan < 0) {
      final localId = -lahan.idLahan;
      if (offline != null) {
        await offline!.sync();
        final row = offline!.rows.where((r) => r['kind'] == 'lahan_baru' && r['local_id'] == localId).firstOrNull;
        final serverId = row?['server_id'];
        if (row?['state'] == 'synced' && serverId is int && serverId > 0) {
          lahan = lahan.copyWith(idLahan: serverId);
        }
      }
      if (lahan.idLahan < 0) {
        _errorMessage = 'Lahan ini belum terkirim. Buka Profil → Perubahan di HP untuk melihat status pengiriman, lalu coba lagi.';
        notifyListeners();
        return false;
      }
    }
    if (offline != null) {
      final current = lahanList.where((l) => l.idLahan == lahan.idLahan).firstOrNull;
      final photoChanged = current != null && current.fotoUrl != lahan.fotoUrl;
      if (current != null && !photoChanged) {
        _isLoading = true;
        _errorMessage = null;
        notifyListeners();
        try {
          final syncedNow = await offline!.addLahanEdit({
            'id_lahan': lahan.idLahan,
            'nama_lahan': lahan.namaLahan,
            'sebelum': {
              'nama_lahan': current.namaLahan,
              'lokasi': current.lokasi ?? 'Lokasi',
              'luas_lahan': current.luasLahan,
            },
            'perubahan': {
              'nama_lahan': lahan.namaLahan,
              'lokasi': lahan.lokasi ?? 'Lokasi',
              'luas_lahan': lahan.luasLahan,
            },
          });
          _lastSavedOffline = !syncedNow;
          if (syncedNow) {
            await loadDaftarLahan();
          } else {
            _isLoading = false;
            notifyListeners();
          }
          return true;
        } catch (e) {
          _isLoading = false;
          _errorMessage = 'Gagal memperbarui lahan: ${e.toString().replaceFirst('Exception: ', '')}';
          notifyListeners();
          return false;
        }
      }
    }
    return _kelolaAksi(() => _repository.updateLahan(lahan), 'Gagal memperbarui lahan');
  }

  /// Menghapus data lahan (FR-03)
  Future<bool> hapusLahan(int idLahan) async {
    if (idLahan < 0) {
      _errorMessage = 'Lahan ini belum terkirim ke server. Periksa menu Perubahan di HP dan selesaikan perubahan yang bermasalah terlebih dahulu.';
      notifyListeners();
      return false;
    }
    return _kelolaAksi(() async {
    final success = await _repository.hapusLahan(idLahan);
    if (success) await offline?.archiveDeleted(kind: 'lahan_baru', serverId: idLahan, includeLahanChildren: true);
    return success;
  }, 'Gagal menghapus lahan');
  }
}
