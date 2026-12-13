import 'dart:convert';

import 'package:agroplan/domain/models/lahan.dart';
import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

/// Cache is separated by server URL and authenticated account ID.
abstract class LahanCache {
  Future<List<Lahan>?> read(String account);
  Future<void> write(String account, List<Lahan> lahan);
  Future<void> remove(String account);
}

class SqliteLahanCache implements LahanCache {
  Future<Database>? _database;

  Future<Database> get _db async {
    try {
      return await (_database ??= _open());
    } catch (_) {
      _database = null;
      rethrow;
    }
  }

  Future<Database> _open() async {
    if (kIsWeb || ![TargetPlatform.android, TargetPlatform.iOS].contains(defaultTargetPlatform)) {
      throw UnsupportedError('Cache SQLite hanya tersedia di Android dan iOS.');
    }
    final directory = await getDatabasesPath();
    return openDatabase(
      '$directory/agroplan_cache.db',
      version: 1,
      onCreate: (db, _) => db.execute(
        'CREATE TABLE lahan_cache (account TEXT PRIMARY KEY, data TEXT NOT NULL)',
      ),
    );
  }

  @override
  Future<List<Lahan>?> read(String account) async {
    final rows = await (await _db).query('lahan_cache', where: 'account = ?', whereArgs: [account]);
    if (rows.isEmpty) return null;
    final items = jsonDecode(rows.single['data'] as String) as List;
    return items.map((item) => Lahan.fromJson(Map<String, dynamic>.from(item as Map))).toList();
  }

  @override
  Future<void> write(String account, List<Lahan> lahan) async {
    await (await _db).insert(
      'lahan_cache',
      {'account': account, 'data': jsonEncode(lahan.map((item) => item.toJson()).toList())},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<void> remove(String account) async {
    await (await _db).delete('lahan_cache', where: 'account = ?', whereArgs: [account]);
  }
}
