import 'dart:io';
import 'dart:async';

import 'package:agroplan/data/services/offline_outbox.dart';
import 'package:agroplan/data/services/offline_sync.dart';
import 'package:agroplan/data/services/offline_manager.dart';
import 'package:agroplan/data/services/api_service.dart';
import 'package:agroplan/config/api_config.dart';
import 'package:agroplan/ui/laporan/view_models/laporan_provider.dart';
import 'package:agroplan/domain/models/laporan_kondisi.dart';
import 'package:agroplan/domain/models/jadwal_perawatan.dart';
import 'package:agroplan/data/repositories/perawatan_repository.dart';
import 'package:agroplan/ui/perawatan/view_models/perawatan_provider.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:agroplan/ui/core/widgets/laporan_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  test('SQLite mempertahankan antrean setelah ditutup, memisahkan akun, dan memulihkan pengiriman', () async {
    final directory = await Directory.systemTemp.createTemp('agroplan_sqlite_test_');
    final path = '${directory.path}/outbox.db';
    try {
      var db = await databaseFactoryFfi.openDatabase(path);
      await OfflineOutbox.createSchema(db);
      var outbox = OfflineOutbox(db);
      final id = await outbox.enqueue(account: 'server|1', kind: 'laporan', payload: {'catatan': 'Hama'}, photoPath: '/private/foto.jpg');
      await outbox.enqueue(account: 'server|2', kind: 'jadwal', payload: {'status': 'Selesai'});
      await outbox.setState('server|1', id, 'sending');
      final operation = (await outbox.list('server|1')).single['operation_id'];
      await db.close();

      db = await databaseFactoryFfi.openDatabase(path);
      outbox = OfflineOutbox(db);
      await outbox.recoverInterrupted('server|1');
      final restored = (await outbox.list('server|1')).single;
      expect(restored['state'], 'pending');
      expect(restored['operation_id'], operation);
      expect(restored['photo_path'], '/private/foto.jpg');
      expect((await outbox.list('server|2')).single['kind'], 'jadwal');
      await outbox.setState('server|2', id, 'synced');
      expect((await outbox.list('server|1')).single['state'], 'pending');
      await db.close();
    } finally {
      await directory.delete(recursive: true);
    }
  });

  test('laporan menyimpan salinan foto dan rollback ketika penulisan database gagal', () async {
    final directory = await Directory.systemTemp.createTemp('agroplan_photo_test_');
    final db = await databaseFactoryFfi.openDatabase('${directory.path}/outbox.db');
    try {
      await OfflineOutbox.createSchema(db);
      final photo = File('${directory.path}/picker.png');
      await photo.writeAsBytes([137, 80, 78, 71, 13, 10, 26, 10, 1]);
      final outbox = OfflineOutbox(db);
      await outbox.enqueueReport(account: 'server|1', payload: {'catatan': 'Hama'}, sourcePhoto: photo.path, directory: directory);
      final path = (await outbox.list('server|1')).single['photo_path'] as String;
      await photo.delete();
      expect(await File(path).exists(), isTrue);
      await expectLater(outbox.enqueueReport(account: '', payload: {}, sourcePhoto: path, directory: directory), throwsArgumentError);
      final files = await Directory('${directory.path}/offline_laporan').list().toList();
      expect(files.length, 1);
    } finally {
      await db.close();
      await directory.delete(recursive: true);
    }
  });

  test('sinkronisasi mengulang ID yang sama setelah respons hilang dan berhenti saat konflik', () async {
    final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    try {
      await OfflineOutbox.createSchema(db);
      final outbox = OfflineOutbox(db);
      await outbox.enqueue(account: 'server|1', kind: 'laporan', payload: {'catatan': 'Hama'});
      await outbox.enqueue(account: 'server|1', kind: 'jadwal', payload: {'status': 'Selesai'});
      final sentIds = <String>[];
      var attempts = 0;
      final sync = OfflineSync(outbox: outbox, currentAccount: () => 'server|1',
          sender: (kind, id, payload, photo) async {
        sentIds.add(id);
        if (attempts++ == 0) throw const SocketException('response lost');
        return kind == 'laporan' ? const OfflineSendResult(201, serverId: 10) : const OfflineSendResult(409);
      });
      await sync.sync('server|1');
      var rows = await outbox.list('server|1');
      expect(rows[0]['state'], 'failed');
      expect(rows[1]['state'], 'pending');
      await sync.sync('server|1');
      rows = await outbox.list('server|1');
      expect(rows[0]['state'], 'synced');
      expect(rows[0]['server_id'], 10);
      expect(sentIds[0], sentIds[1]);
      expect(rows[1]['state'], 'conflict');
    } finally { await db.close(); }
  });

  test('dua pemanggilan sinkronisasi untuk akun yang sama tidak mengirim bersamaan', () async {
    final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    try {
      await OfflineOutbox.createSchema(db);
      final outbox = OfflineOutbox(db);
      await outbox.enqueue(account: 'server|1', kind: 'jadwal', payload: {'status': 'Selesai'});
      final started = Completer<void>();
      final response = Completer<OfflineSendResult>();
      var calls = 0;
      final sync = OfflineSync(outbox: outbox, currentAccount: () => 'server|1',
          sender: (_, _, _, _) { calls++; started.complete(); return response.future; });
      final first = sync.sync('server|1');
      await started.future;
      await sync.sync('server|1');
      expect(calls, 1);
      response.complete(const OfflineSendResult(200));
      await first;
      expect((await outbox.list('server|1')).single['state'], 'synced');
    } finally { await db.close(); }
  });

  test('laporan tersimpan lewat provider dan dikirim dengan ID operasi yang sama', () async {
    final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    await OfflineOutbox.createSchema(db);
    final sent = <String>[];
    final manager = OfflineManager(outbox: OfflineOutbox(db), testSender: (kind, id, payload, photo) async {
      sent.add(id);
      return const OfflineSendResult(201, serverId: 99);
    });
    final provider = LaporanProvider(offline: manager, autoLoad: false);
    try {
      ApiService.setToken(null);
      await manager.activate('${ApiConfig.baseUrl}|1');
      final report = LaporanKondisi(id: 0, idLahan: 1, idSiklus: 2, namaLahan: 'Sawah',
        tanggalLapor: DateTime(2026, 1, 2), jenisKondisi: 'Hama', catatan: 'Catatan');
      expect(await provider.tambahLaporan(report), isTrue);
      expect(provider.laporanList.single.id, lessThan(0));
      expect(provider.statusLokal(provider.laporanList.single.id), 'pending');
      final op = manager.rows.single['operation_id'];
      ApiService.setToken('test-token');
      await manager.sync();
      expect(sent, [op]);
      expect(manager.rows.single['state'], 'synced');
      expect(manager.rows.single['server_id'], 99);
    } finally {
      provider.dispose(); manager.dispose(); ApiService.setToken(null); await db.close();
    }
  });

  test('dua perubahan jadwal offline disimpan berurutan dengan status dasar yang benar', () async {
    final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    await OfflineOutbox.createSchema(db);
    final manager = OfflineManager(outbox: OfflineOutbox(db));
    final repo = PerawatanRepository();
    final provider = PerawatanProvider(repository: repo, offline: manager);
    try {
      ApiService.setToken(null);
      await manager.activate('${ApiConfig.baseUrl}|1');
      repo.terapkanHasil([JadwalPerawatan(id: 1, idLahan: 1, namaLahan: 'Sawah', namaKegiatan: 'Pupuk',
        jenisPerawatan: 'Pupuk', tanggalPelaksanaan: DateTime(2026, 1, 1), tanggalDibuat: DateTime(2026, 1, 1))]);
      await provider.ubahStatusServer(1, 'Ditunda', tanggal: DateTime(2026, 1, 5));
      await provider.ubahStatusServer(1, 'Selesai');
      expect(provider.jadwalList.single.status, StatusPelaksanaan.selesai);
      expect(manager.rows.length, 2);
      final second = jsonDecode(manager.rows[1]['payload'] as String) as Map;
      expect(second['sebelum']['status_pelaksanaan'], 'Ditunda');
      expect(second['sebelum']['tanggal_ditunda'], '2026-01-05');
    } finally {
      provider.dispose(); repo.dispose(); manager.dispose(); await db.close();
    }
  });

  test('antrean laporan dikirim melalui HTTP sungguhan dan respons disimpan', () async {
    final previousOverride = HttpOverrides.current;
    HttpOverrides.global = null;
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    await OfflineOutbox.createSchema(db);
    ApiConfig.setBaseUrl('http://127.0.0.1:${server.port}/api');
    final manager = OfflineManager(outbox: OfflineOutbox(db));
    final gotRequest = Completer<String>();
    server.listen((request) async {
      final body = await utf8.decoder.bind(request).join();
      gotRequest.complete(body);
      request.response.statusCode = 201;
      request.response.headers.contentType = ContentType.json;
      request.response.write('{"success":true,"data":{"id_laporan":99}}');
      await request.response.close();
    });
    try {
      ApiService.setToken(null);
      await manager.activate('${ApiConfig.baseUrl}|1');
      await manager.addReport({'id_lahan': 1, 'id_siklus': 2, 'catatan': 'Hama'}, null);
      final op = manager.rows.single['operation_id'] as String;
      ApiService.setToken('test-token');
      await manager.sync();
      expect(await gotRequest.future.timeout(const Duration(seconds: 5)), contains(op));
      expect(manager.rows.single['state'], 'synced');
      expect(manager.rows.single['server_id'], 99);
    } finally {
      manager.dispose(); ApiService.setToken(null); await db.close(); await server.close(force: true);
      HttpOverrides.global = previousOverride;
    }
  });

  test('antrean akun lama tidak ditampilkan atau dikirim saat berpindah akun', () async {
    final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    await OfflineOutbox.createSchema(db);
    final sent = <String>[];
    final manager = OfflineManager(outbox: OfflineOutbox(db), testSender: (kind, id, payload, photo) async {
      sent.add(id); return const OfflineSendResult(201, serverId: 5);
    });
    try {
      ApiService.setToken(null);
      final firstAccount = '${ApiConfig.baseUrl}|11';
      await manager.activate(firstAccount);
      await manager.addReport({'id_lahan': 1, 'id_siklus': 2, 'catatan': 'Hama'}, null);
      final firstId = manager.rows.single['operation_id'];
      await manager.activate('${ApiConfig.baseUrl}|22');
      ApiService.setToken('token-akun-dua');
      await manager.sync();
      expect(manager.rows, isEmpty);
      expect(sent, isEmpty);
      ApiService.setToken(null);
      await manager.activate(firstAccount);
      expect(manager.rows.single['operation_id'], firstId);
      expect(manager.rows.single['state'], 'pending');
    } finally {
      manager.dispose(); ApiService.setToken(null); await db.close();
    }
  });

  testWidgets('kartu laporan menampilkan status belum terkirim', (tester) async {
    final report = LaporanKondisi(id: -1, idLahan: 1, namaLahan: 'Sawah',
      tanggalLapor: DateTime(2026, 1, 2), jenisKondisi: 'Hama', catatan: 'Ringan');
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: LaporanCard(laporan: report, syncStatus: 'Menunggu dikirim'))));
    expect(find.text('Menunggu dikirim'), findsOneWidget);
  });
}
