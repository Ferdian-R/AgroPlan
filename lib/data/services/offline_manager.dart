import 'dart:async';
import 'dart:convert';

import 'package:agroplan/config/api_config.dart';
import 'package:agroplan/data/services/api_service.dart';
import 'package:agroplan/data/services/offline_outbox.dart';
import 'package:agroplan/data/services/offline_sync.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Mengelola antrean hanya selama akun yang bersangkutan aktif.
class OfflineManager extends ChangeNotifier {
  // Constructor injection allows SQLite integration tests to use an isolated DB.
  // ignore: prefer_initializing_formals
  OfflineManager({OfflineOutbox? outbox, this.testSender}) : _outbox = outbox;
  OfflineOutbox? _outbox;
  final OfflineSender? testSender;
  String? _account;
  Timer? _timer;
  bool _sending = false;
  Completer<void>? _syncCompletion;
  final Set<int> _awaitingResults = {};
  final Set<int> _confirmedResults = {};
  List<Map<String, Object?>> _rows = [];
  int _generation = 0;
  bool _disposed = false;
  void _notify() { if (!_disposed) notifyListeners(); }

  List<Map<String, Object?>> get rows => List.unmodifiable(_rows);
  bool get sending => _sending;
  int get pendingCount => _rows.where((r) => r['state'] != 'synced' && r['state'] != 'archived' && r['state'] != 'removed').length;

  Future<void> setQueueState(int id, String state) async {
    final account = _account;
    if (account == null || _outbox == null) return;
    await _outbox!.setState(account, id, state);
    await refresh();
    if (state == 'pending' || state == 'archived') {
      final inFlight = _syncCompletion?.future;
      unawaited(() async {
        if (inFlight != null) await inFlight;
        if (_account == account) await sync();
      }());
    }
  }

  Future<void> activate(String? account) async {
    final generation = ++_generation;
    _timer?.cancel();
    _account = account;
    _rows = [];
    _notify();
    if (account == null) return;
    try {
      _outbox ??= await OfflineOutbox.open();
    } catch (_) {
      // Perangkat tanpa plugin SQLite tetap dapat menggunakan alur online.
      return;
    }
    if (generation != _generation) return;
    await refresh();
    if (generation != _generation) return;
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => unawaited(sync()));
    unawaited(sync());
  }

  Future<void> refresh() async {
    final account = _account;
    final generation = _generation;
    if (account == null || _outbox == null) return;
    final rows = await _outbox!.list(account);
    if (generation != _generation) return;
    _rows = rows;
    _notify();
  }

  Future<void> clearSynced(List<int> ids) async {
    final account = _account;
    if (account == null || _outbox == null) return;
    await _outbox!.removeSynced(account, ids);
    await refresh();
  }

  /// Sembunyikan hanya salinan operasi yang sudah terkirim saat data server
  /// dihapus. Operasi yang masih menunggu tetap disimpan untuk ditinjau.
  Future<void> archiveDeleted({required String kind, required int serverId, bool includeLahanChildren = false}) async {
    final account = _account;
    if (account == null || _outbox == null) return;
    for (final row in _rows) {
      if (row['state'] != 'synced') continue;
      var matches = row['kind'] == kind && row['server_id'] == serverId;
      if (!matches && includeLahanChildren) {
        try {
          final payload = jsonDecode(row['payload'] as String);
          matches = payload is Map && payload['id_lahan'] == serverId &&
              ['laporan', 'siklus_baru', 'lahan_edit', 'panen_baru'].contains(row['kind']);
        } catch (_) { /* Pertahankan data yang tidak dapat dibaca. */ }
      }
      if (matches) await _outbox!.setState(account, row['local_id'] as int, 'removed');
    }
    await refresh();
  }

  Future<bool> addReport(Map<String, dynamic> payload, String? photo) =>
      _enqueueAndTrySync(() => _outbox!.enqueueReport(
        account: _account!,
        payload: payload,
        sourcePhoto: photo,
      ));

  Future<bool> addStatus(Map<String, dynamic> payload) =>
      _enqueueAndTrySync(() => _outbox!.enqueue(
        account: _account!,
        kind: 'jadwal',
        payload: payload,
      ));

  Future<bool> addLahanCreate(Map<String, dynamic> payload, String? photo) =>
      _enqueueAndTrySync(() => _outbox!.enqueueLahanCreate(
        account: _account!,
        payload: payload,
        sourcePhoto: photo,
      ));

  Future<bool> addLahanEdit(Map<String, dynamic> payload) =>
      _enqueueAndTrySync(() => _outbox!.enqueue(
        account: _account!,
        kind: 'lahan_edit',
        payload: payload,
      ));

  Future<bool> addSiklusCreate(Map<String, dynamic> payload) =>
      _enqueueAndTrySync(() => _outbox!.enqueue(
        account: _account!,
        kind: 'siklus_baru',
        payload: payload,
      ));

  Future<bool> addPanenCreate(Map<String, dynamic> payload) =>
      _enqueueAndTrySync(() => _outbox!.enqueue(
        account: _account!,
        kind: 'panen_baru',
        payload: payload,
      ));

  Future<bool> _enqueueAndTrySync(Future<int> Function() enqueue) async {
    final account = _account;
    if (account == null || _outbox == null) throw StateError('Sesi offline belum siap.');
    final localId = await enqueue();
    _awaitingResults.add(localId);
    try {
      await refresh();
      await (() async {
        await sync();
        // A sync that was already running may have taken its queue snapshot
        // before this row was inserted. Start another pass in that case.
        if (_account == account && _rows.any((r) => r['local_id'] == localId && r['state'] == 'pending')) {
          await sync();
        }
      })().timeout(const Duration(seconds: 10), onTimeout: () {});
      return _confirmedResults.contains(localId) ||
          _rows.any((r) => r['local_id'] == localId && r['state'] == 'synced');
    } finally {
      _awaitingResults.remove(localId);
      _confirmedResults.remove(localId);
    }
  }

  static String _endpointForKind(String kind) => switch (kind) {
    'laporan' => 'laporan',
    'jadwal' => 'jadwal/status',
    'lahan_edit' => 'lahan/edit',
    'lahan_baru' => 'lahan',
    'siklus_baru' => 'siklus',
    'panen_baru' => 'panen',
    _ => throw ArgumentError('Jenis operasi offline tidak dikenali: $kind'),
  };

  static String _idKeyForKind(String kind) => switch (kind) {
    'laporan' => 'id_laporan',
    'jadwal' => 'id_jadwal',
    'lahan_edit' || 'lahan_baru' => 'id_lahan',
    'siklus_baru' => 'id_siklus',
    'panen_baru' => 'id_panen',
    _ => 'id',
  };

  Future<void> sync() async {
    if (_sending) {
      await _syncCompletion?.future;
      return;
    }
    final account = _account;
    final usedToken = ApiService.currentToken;
    final token = ApiService.authorizationHeaders['Authorization'];
    if (account == null || token == null || _outbox == null) return;
    _sending = true;
    final completion = Completer<void>();
    _syncCompletion = completion;
    _notify();
    try {
      final sync = OfflineSync(outbox: _outbox!, currentAccount: () => _account,
        onSynced: (id) {
          if (_account == account && _awaitingResults.contains(id)) _confirmedResults.add(id);
        },
        sender: (kind, operationId, payload, photo) async {
          if (_account != account || ApiService.authorizationHeaders['Authorization'] != token) throw StateError('Sesi berubah');
          if (!account.startsWith('${ApiConfig.baseUrl}|')) throw StateError('Server berubah');
          if (testSender != null) return testSender!(kind, operationId, payload, photo);

          final uri = Uri.parse('${ApiConfig.baseUrl}/offline/${_endpointForKind(kind)}');
          final http.Response response;
          if (kind == 'laporan' || kind == 'lahan_baru') {
            final request = http.MultipartRequest('POST', uri)..headers['Authorization'] = token;
            request.fields.addAll({
              for (final e in payload.entries)
                if (e.value != null) e.key: e.value.toString(),
              'operation_id': operationId,
            });
            if (photo != null) {
              request.files.add(await const ApiService().fileFromPath('foto', photo));
            }
            if (_account != account || ApiService.authorizationHeaders['Authorization'] != token) {
              throw StateError('Sesi berubah');
            }
            response = await (() async => http.Response.fromStream(await request.send()))()
                .timeout(const Duration(seconds: 15));
          } else {
            response = await http.post(
              uri,
              headers: {'Authorization': token, 'Content-Type': 'application/json'},
              body: jsonEncode({...payload, 'operation_id': operationId}),
            ).timeout(const Duration(seconds: 15));
          }

          if (response.statusCode == 401) {
            ApiService.checkUnauthorized(401, uri, usedToken);
          }

          int? serverId;
          if (response.statusCode >= 200 && response.statusCode < 300) {
            final data = jsonDecode(response.body)['data'];
            final idKey = _idKeyForKind(kind);
            if (data is! Map || data[idKey] is! int) {
              throw const FormatException('Respons server tidak lengkap.');
            }
            if (kind == 'jadwal' && data['id_jadwal'] != payload['id_jadwal']) {
              throw const FormatException('Respons server tidak sesuai jadwal.');
            }
            if (kind != 'jadwal' && kind != 'lahan_edit') {
              serverId = data[idKey] as int;
            }
          }
          return OfflineSendResult(response.statusCode, serverId: serverId);
        });
      await sync.sync(account);
    } finally {
      _sending = false;
      try {
        await refresh();
      } finally {
        if (!completion.isCompleted) completion.complete();
        if (identical(_syncCompletion, completion)) _syncCompletion = null;
      }
    }
  }

  @override
  void dispose() { _disposed = true; _generation++; _account = null; _timer?.cancel(); super.dispose(); }
}
