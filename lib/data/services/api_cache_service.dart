import 'dart:async';
import 'dart:convert';

import 'package:agroplan/config/api_config.dart';
import 'package:agroplan/data/services/api_service.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:sqflite/sqflite.dart';

/// Stores successful list responses only; credentials and photos are excluded.
abstract class ApiSnapshotStore {
  Future<String?> read(String account, String resource);
  Future<void> write(String account, String resource, String body);
  Future<void> clear(String account);
}

class SqliteApiSnapshotStore implements ApiSnapshotStore {
  Future<Database>? _opening;
  Future<Database> get _db async {
    try {
      return await (_opening ??= _open());
    } catch (_) {
      _opening = null;
      rethrow;
    }
  }

  Future<Database> _open() async {
    if (kIsWeb || ![TargetPlatform.android, TargetPlatform.iOS].contains(defaultTargetPlatform)) {
      throw UnsupportedError('SQLite hanya tersedia di Android dan iOS.');
    }
    final directory = await getDatabasesPath();
    return openDatabase('$directory/agroplan_api_cache.db', version: 1,
        onCreate: (db, _) => db.execute('CREATE TABLE snapshots '
            '(account TEXT NOT NULL, resource TEXT NOT NULL, body TEXT NOT NULL, '
            'PRIMARY KEY (account, resource))'));
  }

  @override
  Future<String?> read(String account, String resource) async {
    final rows = await (await _db).query('snapshots', columns: ['body'],
        where: 'account = ? AND resource = ?', whereArgs: [account, resource]);
    return rows.isEmpty ? null : rows.single['body'] as String;
  }

  @override
  Future<void> write(String account, String resource, String body) async {
    await (await _db).insert('snapshots', {'account': account, 'resource': resource, 'body': body},
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  @override
  Future<void> clear(String account) async {
    await (await _db).delete('snapshots', where: 'account = ?', whereArgs: [account]);
  }
}

class CachedApiService extends ApiService {
  CachedApiService({ApiSnapshotStore? store, this.fetch})
      : _store = store ?? SqliteApiSnapshotStore();

  final ApiSnapshotStore _store;
  final Future<http.Response> Function(Uri)? fetch;
  final ValueNotifier<Set<String>> staleResources = ValueNotifier({});
  String? _account;
  int _version = 0;
  Future<void> _pending = Future.value();

  void setAccount(String? account) {
    if (_account == account) return;
    _account = account;
    _version++;
    staleResources.value = {};
  }

  String? _resource(Uri uri) {
    if (uri.hasQuery || uri.hasFragment) return null;
    for (final entry in <String, String>{
      ApiConfig.siklus: 'siklus',
      ApiConfig.jadwal: 'jadwal',
      ApiConfig.laporan: 'laporan',
      ApiConfig.panen: 'panen',
    }.entries) {
      if (uri == Uri.parse(entry.key)) return entry.value;
    }
    return null;
  }

  void _mark(String resource, bool stale) {
    final next = {...staleResources.value};
    stale ? next.add(resource) : next.remove(resource);
    staleResources.value = next;
  }

  @override
  Future<http.Response> get(Uri uri) async {
    final resource = _resource(uri);
    final account = _account;
    if (resource == null || account == null || ApiService.authorizationHeaders.isEmpty) {
      return fetch != null ? fetch!(uri) : super.get(uri);
    }
    final version = _version;
    final token = ApiService.authorizationHeaders['Authorization'];
    bool active() => version == _version && token == ApiService.authorizationHeaders['Authorization'];
    try {
      final response = await (fetch != null ? fetch!(uri) : super.get(uri))
          .timeout(const Duration(seconds: 12));
      if (!active()) return response;
      if (response.statusCode == 200) {
        _mark(resource, false);
        try {
          final decoded = jsonDecode(response.body);
          if (decoded is Map && decoded['data'] is List) {
            _pending = _pending.then((_) async {
              if (active()) await _store.write(account, resource, response.body);
            }).catchError((_) {});
            await _pending;
          }
        } on FormatException { /* repositories handle invalid responses */ }
      } else if (response.statusCode == 401 || response.statusCode == 403) {
        await invalidate();
        if (response.statusCode == 401 && fetch != null) {
          ApiService.checkUnauthorized(401, uri, ApiService.currentToken);
        }
      }
      return response;
    } on TimeoutException {
      return _fallback(account, resource, active);
    } on http.ClientException {
      return _fallback(account, resource, active);
    } on Exception {
      return _fallback(account, resource, active);
    }
  }

  Future<http.Response> _fallback(String account, String resource, bool Function() active) async {
    await _pending;
    if (!active()) throw StateError('Sesi berubah.');
    String? data;
    try { data = await _store.read(account, resource); } catch (_) { /* optional cache */ }
    if (!active() || data == null) throw StateError('Data tersimpan tidak tersedia.');
    _mark(resource, true);
    return http.Response(data, 200, headers: {'content-type': 'application/json; charset=utf-8'});
  }

  /// Invalidate related snapshots before a write, including multipart writes.
  Future<void> invalidate() async {
    final account = _account;
    _version++;
    if (account == null) return;
    _pending = _pending.then((_) => _store.clear(account)).catchError((_) {});
    await _pending;
  }

  @override
  Future<void> invalidateReadCache() => invalidate();

  @override
  Future<http.Response> post(Uri uri, {Map<String, String>? headers, Object? body}) async {
    final response = await super.post(uri, headers: headers, body: body);
    if (response.statusCode >= 200 && response.statusCode < 300) await invalidate();
    return response;
  }

  @override
  Future<http.Response> put(Uri uri, {Map<String, String>? headers, Object? body}) async {
    final response = await super.put(uri, headers: headers, body: body);
    if (response.statusCode >= 200 && response.statusCode < 300) await invalidate();
    return response;
  }

  @override
  Future<http.Response> delete(Uri uri, {Map<String, String>? headers, Object? body}) async {
    final response = await super.delete(uri, headers: headers, body: body);
    if (response.statusCode >= 200 && response.statusCode < 300) await invalidate();
    return response;
  }
}
