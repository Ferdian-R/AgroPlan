import 'dart:convert';
import 'dart:math';
import 'dart:io';

import 'package:sqflite/sqflite.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter/services.dart';

/// Persistent queue. Values are scoped to the authenticated account and server;
/// tokens and passwords must never be placed in payloads.
class OfflineOutbox {
  OfflineOutbox(this.database);
  final Database database;

  static const Set<String> supportedKinds = {
    'laporan',
    'jadwal',
    'lahan_edit',
    'lahan_baru',
    'siklus_baru',
    'panen_baru',
  };

  static Future<void> createSchema(Database db) async {
    await db.execute('''CREATE TABLE IF NOT EXISTS offline_outbox (
      local_id INTEGER PRIMARY KEY AUTOINCREMENT,
      account TEXT NOT NULL,
      operation_id TEXT NOT NULL,
      kind TEXT NOT NULL,
      payload TEXT NOT NULL,
      photo_path TEXT,
      state TEXT NOT NULL DEFAULT 'pending',
      error TEXT,
      server_id INTEGER,
      created_at TEXT NOT NULL,
      UNIQUE(account, operation_id)
    )''');
    await db.execute('CREATE INDEX IF NOT EXISTS outbox_account_state ON offline_outbox(account, state, local_id)');
  }

  static Future<OfflineOutbox> open() async {
    final directory = await getDatabasesPath();
    final db = await openDatabase('$directory/agroplan_outbox.db', version: 1,
        onCreate: (db, _) => createSchema(db));
    return OfflineOutbox(db);
  }

  static String newOperationId() {
    final rng = Random.secure();
    final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes.map((n) => n.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }

  Future<int> enqueue({
    required String account,
    required String kind,
    required Map<String, dynamic> payload,
    String? photoPath,
    String? operationId,
  }) async {
    if (account.isEmpty || !supportedKinds.contains(kind)) {
      throw ArgumentError('Akun atau jenis operasi tidak valid.');
    }
    final id = operationId ?? newOperationId();
    return database.transaction((txn) => txn.insert('offline_outbox', {
      'account': account,
      'operation_id': id,
      'kind': kind,
      'payload': jsonEncode(payload),
      'photo_path': photoPath,
      'state': 'pending',
      'created_at': DateTime.now().toUtc().toIso8601String(),
    }));
  }

  /// Persist the photo before the queue row, so a successful save never
  /// references the temporary image-picker file.
  Future<int> enqueueReport({
    required String account,
    required Map<String, dynamic> payload,
    String? sourcePhoto,
    Directory? directory,
  }) =>
      enqueueWithPhoto(
        account: account,
        kind: 'laporan',
        folderName: 'offline_laporan',
        payload: payload,
        sourcePhoto: sourcePhoto,
        directory: directory,
      );

  Future<int> enqueueLahanCreate({
    required String account,
    required Map<String, dynamic> payload,
    String? sourcePhoto,
    Directory? directory,
  }) =>
      enqueueWithPhoto(
        account: account,
        kind: 'lahan_baru',
        folderName: 'offline_lahan',
        payload: payload,
        sourcePhoto: sourcePhoto,
        directory: directory,
      );

  Future<int> enqueueWithPhoto({
    required String account,
    required String kind,
    required String folderName,
    required Map<String, dynamic> payload,
    String? sourcePhoto,
    Directory? directory,
  }) async {
    final operationId = newOperationId();
    File? copy;
    if (sourcePhoto != null && sourcePhoto.isNotEmpty) {
      if (!sourcePhoto.startsWith('assets/')) {
        final size = await File(sourcePhoto).length();
        if (size <= 0 || size > 5 * 1024 * 1024) {
          throw const FormatException('Ukuran foto maksimal 5 MB.');
        }
      }
      final asset = sourcePhoto.startsWith('assets/') ? await rootBundle.load(sourcePhoto) : null;
      final bytes = asset != null
          ? asset.buffer.asUint8List(asset.offsetInBytes, asset.lengthInBytes)
          : await File(sourcePhoto).readAsBytes();
      if (bytes.isEmpty || bytes.length > 5 * 1024 * 1024) {
        throw const FormatException('Ukuran foto maksimal 5 MB.');
      }
      final isJpeg = bytes.length >= 3 && bytes[0] == 0xff && bytes[1] == 0xd8 && bytes[2] == 0xff;
      final isPng = bytes.length >= 8 && const [137, 80, 78, 71, 13, 10, 26, 10].asMap().entries.every((e) => bytes[e.key] == e.value);
      final isWebp = bytes.length >= 12 && ascii.decode(bytes.sublist(0, 4), allowInvalid: true) == 'RIFF' && ascii.decode(bytes.sublist(8, 12), allowInvalid: true) == 'WEBP';
      if (!isJpeg && !isPng && !isWebp) {
        throw const FormatException('Foto harus JPEG, PNG, atau WebP.');
      }
      final root = directory ?? await getApplicationDocumentsDirectory();
      final folder = Directory('${root.path}/$folderName');
      await folder.create(recursive: true);
      copy = File('${folder.path}/$operationId.${isJpeg ? 'jpg' : isPng ? 'png' : 'webp'}');
      await copy.create(exclusive: true);
      try {
        await copy.writeAsBytes(bytes, flush: true);
      } catch (_) {
        await copy.delete();
        rethrow;
      }
    }
    try {
      return await enqueue(
        account: account,
        kind: kind,
        payload: payload,
        photoPath: copy?.path,
        operationId: operationId,
      );
    } catch (_) {
      if (copy != null && await copy.exists()) await copy.delete();
      rethrow;
    }
  }

  Future<List<Map<String, Object?>>> list(String account) => database.query(
      'offline_outbox', where: 'account = ?', whereArgs: [account], orderBy: 'local_id ASC');

  Future<void> removeSynced(String account, List<int> ids) async {
    for (final id in ids) {
      await database.delete('offline_outbox', where: 'account = ? AND local_id = ? AND state = ?',
          whereArgs: [account, id, 'synced']);
    }
  }

  Future<void> setState(String account, int localId, String state, {String? error, int? serverId}) async {
    if (!['pending', 'sending', 'failed', 'conflict', 'synced', 'archived', 'removed'].contains(state)) {
      throw ArgumentError('Status antrean tidak valid.');
    }
    await database.update('offline_outbox', {'state': state, 'error': error, 'server_id': ?serverId},
        where: 'account = ? AND local_id = ?', whereArgs: [account, localId]);
  }

  /// After an unexpected stop, a sending operation must be retried with the
  /// same operation ID; the server decides whether it was already committed.
  Future<void> recoverInterrupted(String account) async {
    await database.update('offline_outbox', {'state': 'pending'},
        where: 'account = ? AND state = ?', whereArgs: [account, 'sending']);
  }
}
