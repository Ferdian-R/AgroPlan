import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:agroplan/data/services/api_service.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

/// Menyimpan foto lahan/laporan dari server ke penyimpanan lokal perangkat
/// agar tetap tampil saat pengguna berada dalam mode offline.
class PhotoCacheService {
  PhotoCacheService({
    Future<Directory> Function()? directoryProvider,
    Future<http.Response> Function(Uri, {Map<String, String>? headers})? httpGet,
  }) : _directoryProvider = directoryProvider ?? getApplicationSupportDirectory,
       _httpGet = httpGet ?? http.get;

  static final PhotoCacheService instance = PhotoCacheService();

  final Future<Directory> Function() _directoryProvider;
  final Future<http.Response> Function(Uri, {Map<String, String>? headers}) _httpGet;

  String _account = 'default';
  final Map<String, File> _memoryFiles = {};
  final Map<String, Future<File?>> _inFlight = {};
  Directory? _cachedRootDir;
  bool _storageUnavailable = false;

  /// Mengatur cakupan akun aktif agar cache foto terpisah per akun/server.
  void setAccount(String? account) {
    final next = (account == null || account.isEmpty) ? 'default' : account;
    if (_account == next) return;
    _account = next;
    _memoryFiles.clear();
    _inFlight.clear();
  }

  /// Mengembalikan file lokal secara sinkron jika sudah ada di memori atau disk yang telah diinisialisasi.
  File? getCachedFileSync(String url) {
    if (kIsWeb || !_isRemoteUrl(url)) return null;
    final key = _cacheKey(url);
    final file = _memoryFiles[key];
    if (file != null && file.existsSync()) return file;
    if (_cachedRootDir != null) {
      final accountHash = _stableHexHash(_account);
      final urlHash = _stableHexHash(key);
      final diskFile = File('${_cachedRootDir!.path}/agroplan_photo_cache/$accountHash/$urlHash.img');
      if (diskFile.existsSync() && diskFile.lengthSync() > 0) {
        _memoryFiles[key] = diskFile;
        return diskFile;
      }
    }
    return null;
  }

  /// Mengambil file dari cache disk atau mengunduh dari server jika tersedia.
  Future<File?> getOrFetch(String url) async {
    if (kIsWeb || !_isRemoteUrl(url)) return null;
    final existing = await getCachedFile(url);
    if (existing != null) return existing;
    return fetchAndCache(url);
  }

  /// Membaca file cache dari disk jika tersedia.
  Future<File?> getCachedFile(String url) async {
    if (kIsWeb || !_isRemoteUrl(url)) return null;
    final key = _cacheKey(url);
    final inMem = _memoryFiles[key];
    if (inMem != null && await inMem.exists()) return inMem;

    final file = await _targetFile(key);
    if (file == null) return null;
    if (await file.exists() && await file.length() > 0) {
      _memoryFiles[key] = file;
      return file;
    }
    return null;
  }

  /// Mengunduh foto dari server dengan header otorisasi dan menyimpannya ke disk.
  Future<File?> fetchAndCache(String url) async {
    if (kIsWeb || !_isRemoteUrl(url) || _storageUnavailable) return null;
    final key = _cacheKey(url);
    final pending = _inFlight[key];
    if (pending != null) return pending;

    final accountAtStart = _account;
    final task = _downloadAndPersist(accountAtStart, key, url);
    _inFlight[key] = task;
    try {
      return await task;
    } finally {
      if (identical(_inFlight[key], task)) {
        _inFlight.remove(key);
      }
    }
  }

  /// Mengunduh terlebih dahulu daftar URL foto agar siap diakses saat offline.
  Future<void> prefetchUrls(Iterable<String?> urls) async {
    if (kIsWeb || _storageUnavailable) return;
    final targets = urls
        .whereType<String>()
        .where(_isRemoteUrl)
        .toSet()
        .toList();
    if (targets.isEmpty) return;

    const batchSize = 4;
    for (var i = 0; i < targets.length; i += batchSize) {
      final end = (i + batchSize < targets.length) ? i + batchSize : targets.length;
      final batch = targets.sublist(i, end);
      await Future.wait(batch.map((url) async {
        final cached = await getCachedFile(url);
        if (cached == null) {
          await fetchAndCache(url);
        }
      }));
    }
  }

  /// Apakah penyimpanan lokal tersedia (false di widget test tanpa channel).
  bool get isStorageUnavailable => _storageUnavailable;

  Future<File?> _downloadAndPersist(String account, String key, String url) async {
    final target = await _targetFileForAccount(account, key);
    if (target == null) return null;
    try {
      final uri = Uri.parse(url);
      final response = await _httpGet(
        uri,
        headers: ApiService.headersForUrl(url),
      ).timeout(const Duration(seconds: 10));
      if (response.statusCode != 200 || response.bodyBytes.isEmpty) {
        return null;
      }
      await target.parent.create(recursive: true);
      final temp = File('${target.path}.tmp_${DateTime.now().microsecondsSinceEpoch}');
      await temp.writeAsBytes(response.bodyBytes, flush: true);
      if (await target.exists()) {
        await target.delete();
      }
      final saved = await temp.rename(target.path);
      if (_account == account) {
        _memoryFiles[key] = saved;
      }
      return saved;
    } catch (_) {
      return null;
    }
  }

  Future<File?> _targetFile(String key) => _targetFileForAccount(_account, key);

  Future<File?> _targetFileForAccount(String account, String key) async {
    if (_storageUnavailable) return null;
    try {
      _cachedRootDir ??= await _directoryProvider();
      final accountHash = _stableHexHash(account);
      final urlHash = _stableHexHash(key);
      return File('${_cachedRootDir!.path}/agroplan_photo_cache/$accountHash/$urlHash.img');
    } catch (_) {
      _storageUnavailable = true;
      return null;
    }
  }

  String _cacheKey(String url) => '$_account|$url';

  static bool _isRemoteUrl(String url) =>
      url.startsWith('http://') || url.startsWith('https://');

  /// Hash deterministik 128-bit berbasis FNV-1a tanpa dependensi eksternal.
  static String _stableHexHash(String input) {
    final bytes = utf8.encode(input);
    var h1 = 0x811c9dc5;
    var h2 = 0x01000193;
    for (var i = 0; i < bytes.length; i++) {
      h1 ^= bytes[i];
      h1 = (h1 * 0x01000193) & 0xffffffff;
      h2 ^= (bytes[i] + i) & 0xff;
      h2 = (h2 * 0x811c9dc5) & 0xffffffff;
    }
    return '${h1.toRadixString(16).padLeft(8, '0')}${h2.toRadixString(16).padLeft(8, '0')}';
  }
}
