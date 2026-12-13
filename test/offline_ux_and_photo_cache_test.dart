import 'dart:convert';
import 'dart:io';

import 'package:agroplan/app.dart';
import 'package:agroplan/config/api_config.dart';
import 'package:agroplan/data/repositories/auth_repository.dart';
import 'package:agroplan/data/repositories/perawatan_repository.dart';
import 'package:agroplan/data/services/api_service.dart';
import 'package:agroplan/data/services/offline_manager.dart';
import 'package:agroplan/data/services/offline_outbox.dart';
import 'package:agroplan/data/services/offline_sync.dart';
import 'package:agroplan/data/services/photo_cache_service.dart';
import 'package:agroplan/domain/models/jadwal_perawatan.dart';
import 'package:agroplan/domain/models/lahan.dart';
import 'package:agroplan/domain/models/laporan_kondisi.dart';
import 'package:agroplan/domain/models/riwayat_panen.dart';
import 'package:agroplan/domain/models/siklus_tanam.dart';
import 'package:agroplan/ui/auth/view_models/auth_provider.dart';
import 'package:agroplan/ui/core/widgets/app_photo_image.dart';
import 'package:agroplan/ui/core/widgets/offline_info_dialog.dart';
import 'package:agroplan/ui/core/widgets/offline_queue_dialog.dart';
import 'package:agroplan/ui/lahan/view_models/lahan_provider.dart';
import 'package:agroplan/ui/lahan/view_models/siklus_provider.dart';
import 'package:agroplan/ui/laporan/view_models/laporan_provider.dart';
import 'package:agroplan/ui/perawatan/view_models/panen_provider.dart';
import 'package:agroplan/ui/perawatan/view_models/perawatan_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

final _valid1x1Png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  tearDown(() {
    ApiService.setToken(null);
    OfflineInfoDialog.resetOfflineNotice();
  });

  test('PhotoCacheService menyimpan foto ke disk saat online dan tetap menyajikannya saat offline', () async {
    final dir = await Directory.systemTemp.createTemp('agroplan_photo_cache_test_');
    try {
      var online = true;
      var fetchCount = 0;
      ApiService.setToken('token-abc');
      final url = '${ApiConfig.lahan}/1/foto?v=foto1.png';

      final cache = PhotoCacheService(
        directoryProvider: () async => dir,
        httpGet: (uri, {headers}) async {
          fetchCount++;
          if (!online) throw const SocketException('offline');
          return http.Response.bytes(_valid1x1Png, 200);
        },
      )..setAccount('${ApiConfig.baseUrl}|1');

      await cache.prefetchUrls([url]);
      expect(fetchCount, 1);

      // Simulasikan restart memori & mode offline
      online = false;
      final coldCache = PhotoCacheService(
        directoryProvider: () async => dir,
        httpGet: (uri, {headers}) async => throw const SocketException('offline'),
      )..setAccount('${ApiConfig.baseUrl}|1');

      final cachedFile = await coldCache.getOrFetch(url);
      expect(cachedFile, isNotNull);
      expect(await cachedFile!.readAsBytes(), _valid1x1Png);

      // Akun lain tidak boleh membaca cache akun sebelumnya
      coldCache.setAccount('${ApiConfig.baseUrl}|2');
      expect(await coldCache.getCachedFile(url), isNull);
    } finally {
      await dir.delete(recursive: true);
    }
  });

  testWidgets('AppPhotoImage menampilkan foto dari cache lokal saat offline', (tester) async {
    late Directory dir;
    late PhotoCacheService offlineCache;
    final url = '${ApiConfig.lahan}/9/foto?v=kebun.png';

    await tester.runAsync(() async {
      dir = await Directory.systemTemp.createTemp('agroplan_app_photo_widget_');
      final onlineCache = PhotoCacheService(
        directoryProvider: () async => dir,
        httpGet: (_, {headers}) async => http.Response.bytes(_valid1x1Png, 200),
      )..setAccount('server|1');
      await onlineCache.prefetchUrls([url]);

      offlineCache = PhotoCacheService(
        directoryProvider: () async => dir,
        httpGet: (_, {headers}) async => throw const SocketException('offline'),
      )..setAccount('server|1');
      await offlineCache.getCachedFile(url);
    });

    try {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AppPhotoImage(
              path: url,
              cacheService: offlineCache,
              fallback: const Text('FALLBACK'),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(Image), findsOneWidget);
      expect(find.text('FALLBACK'), findsNothing);
    } finally {
      await tester.runAsync(() => dir.delete(recursive: true));
    }
  });

  testWidgets('AgroPlanApp tidak menampilkan banner kuning di atas layar', (tester) async {
    await tester.pumpWidget(const AgroPlanApp(initialRoute: '/login'));
    await tester.pump();
    expect(find.textContaining('perubahan belum terkirim'), findsNothing);
    expect(find.textContaining('Menampilkan data tersimpan'), findsNothing);
  });

  testWidgets('OfflineInfoDialog menampilkan pop-up konfirmasi input saat offline', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: ElevatedButton(
              onPressed: () => OfflineInfoDialog.showSavedOffline(
                context,
                message: 'Data berhasil diinputkan, namun belum terkirim karena sedang offline.',
              ),
              child: const Text('Buka'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Buka'));
    await tester.pumpAndSettle();

    expect(find.text('Data Berhasil Diinputkan'), findsOneWidget);
    expect(find.textContaining('belum terkirim karena sedang offline'), findsOneWidget);
    expect(find.text('Lihat Antrean Perubahan'), findsOneWidget);

    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.text('Data Berhasil Diinputkan'), findsNothing);
  });

  test('LaporanProvider dan PerawatanProvider menandai lastSavedOffline dengan akurat', () async {
    final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    await OfflineOutbox.createSchema(db);
    var online = false;
    final manager = OfflineManager(
      outbox: OfflineOutbox(db),
      testSender: (kind, id, payload, photo) async {
        if (!online) throw const SocketException('offline');
        return OfflineSendResult(201, serverId: kind == 'laporan' ? 50 : null);
      },
    );
    final laporanProvider = LaporanProvider(offline: manager, autoLoad: false);
    final perawatanRepo = PerawatanRepository();
    final perawatanProvider = PerawatanProvider(repository: perawatanRepo, offline: manager);
    try {
      ApiService.setToken('token-uji');
      await manager.activate('${ApiConfig.baseUrl}|1');

      // Saat offline: tersimpan lokal dan ditandai lastSavedOffline = true
      final laporan = LaporanKondisi(
        id: 0,
        idLahan: 1,
        idSiklus: 2,
        namaLahan: 'Lahan Uji',
        tanggalLapor: DateTime(2026, 12, 13),
        jenisKondisi: 'Hama',
        catatan: 'Hama wereng terdeteksi',
      );
      expect(await laporanProvider.tambahLaporan(laporan), isTrue);
      expect(laporanProvider.lastSavedOffline, isTrue);

      perawatanRepo.terapkanHasil([
        JadwalPerawatan(
          id: 10,
          idLahan: 1,
          namaLahan: 'Lahan Uji',
          namaKegiatan: 'Pemupukan',
          jenisPerawatan: 'Pupuk',
          tanggalPelaksanaan: DateTime(2026, 12, 13),
          tanggalDibuat: DateTime(2026, 12, 1),
        ),
      ]);
      await perawatanProvider.ubahStatusServer(10, 'Selesai');
      expect(perawatanProvider.lastSavedOffline, isTrue);

      // Saat online: langsung terkirim dan lastSavedOffline = false
      online = true;
      expect(await laporanProvider.tambahLaporan(laporan), isTrue);
      expect(laporanProvider.lastSavedOffline, isFalse);
    } finally {
      laporanProvider.dispose();
      perawatanProvider.dispose();
      perawatanRepo.dispose();
      manager.dispose();
      await db.close();
    }
  });

  test('Antrean SQLite offline menangani tambah/ubah lahan, siklus baru, dan panen baru', () async {
    final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    await OfflineOutbox.createSchema(db);
    final manager = OfflineManager(
      outbox: OfflineOutbox(db),
      testSender: (_, _, _, _) async => throw const SocketException('offline'),
    );
    final lahanProvider = LahanProvider(offline: manager, autoLoad: false);
    final siklusProvider = SiklusProvider(offline: manager, autoLoad: false);
    final panenProvider = PanenProvider(offline: manager, autoLoad: false);
    try {
      ApiService.setToken('token-uji');
      await manager.activate('${ApiConfig.baseUrl}|1');

      expect(
        await lahanProvider.tambahLahan(
          const Lahan(idLahan: 0, namaLahan: 'Kebun Offline', luasLahan: 1.5, lokasi: 'Sleman'),
        ),
        isTrue,
      );
      expect(lahanProvider.lastSavedOffline, isTrue);
      expect(lahanProvider.lahanList.any((l) => l.namaLahan == 'Kebun Offline' && l.idLahan < 0), isTrue);

      expect(
        await siklusProvider.tambahSiklus(
          siklus: SiklusTanam(
            idSiklus: 0,
            idLahan: 1,
            namaLahan: 'Sawah Utama',
            komoditas: 'Padi',
            tanggalRencanaTanam: DateTime(2026, 12, 13),
          ),
        ),
        isTrue,
      );
      expect(siklusProvider.lastSavedOffline, isTrue);
      expect(siklusProvider.siklusList.any((s) => s.namaLahan == 'Sawah Utama' && s.idSiklus < 0), isTrue);

      expect(
        await panenProvider.catatPanen(
          panen: RiwayatPanen(
            idPanen: 0,
            idSiklus: 5,
            idLahan: 1,
            namaLahan: 'Sawah Utama',
            komoditas: 'Padi',
            luasLahan: 1.0,
            tanggalPanen: DateTime(2026, 12, 13),
            jumlahHasilTon: 4.8,
            estimasiHasilTon: 5.0,
            tanggalDibuat: DateTime(2026, 12, 13),
          ),
          selesaikanSiklus: (_) async => true,
        ),
        isTrue,
      );
      expect(panenProvider.lastSavedOffline, isTrue);
      expect(panenProvider.riwayatList.any((p) => p.jumlahHasilTon == 4.8 && p.idPanen < 0), isTrue);
    } finally {
      lahanProvider.dispose();
      siklusProvider.dispose();
      panenProvider.dispose();
      manager.dispose();
      await db.close();
    }
  });

  testWidgets('OfflineQueueDialog menampilkan label akurat untuk seluruh jenis operasi offline', (tester) async {
    late Database db;
    late OfflineManager manager;
    final account = '${ApiConfig.baseUrl}|1';

    await tester.runAsync(() async {
      db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
      await OfflineOutbox.createSchema(db);
      final outbox = OfflineOutbox(db);
      await outbox.enqueue(
        account: account,
        kind: 'lahan_edit',
        payload: {'id_lahan': 2, 'perubahan': {'nama_lahan': 'Sawah Timur Baru'}},
      );
      await outbox.enqueue(
        account: account,
        kind: 'siklus_baru',
        payload: {'nama_lahan': 'Sawah Timur Baru', 'komoditas': 'Jagung'},
      );
      await outbox.enqueue(
        account: account,
        kind: 'panen_baru',
        payload: {'nama_lahan': 'Sawah Timur Baru', 'jumlah_hasil_ton': 3.5},
      );
      manager = OfflineManager(outbox: outbox);
      await manager.activate(account);
    });

    try {
      await tester.pumpWidget(
        ChangeNotifierProvider<OfflineManager>.value(
          value: manager,
          child: const MaterialApp(home: Scaffold(body: OfflineQueueDialog())),
        ),
      );
      await tester.pump();

      expect(find.text('Ubah data lahan'), findsOneWidget);
      expect(find.text('Siklus tanam baru'), findsOneWidget);
      expect(find.text('Catatan hasil panen'), findsOneWidget);
      expect(find.textContaining('Sawah Timur Baru'), findsWidgets);
    } finally {
      manager.dispose();
      await tester.runAsync(() => db.close());
    }
  });

  test('ApiService.checkUnauthorized memicu onUnauthorized hanya untuk endpoint terproteksi saat token aktif', () {
    var triggered = 0;
    ApiService.onUnauthorized = () => triggered++;
    try {
      ApiService.setToken('token-aktif');
      // Endpoint password/login tidak boleh memicu force-logout
      ApiService.checkUnauthorized(401, Uri.parse(ApiConfig.authLogin), 'token-aktif');
      ApiService.checkUnauthorized(401, Uri.parse(ApiConfig.authChangePassword), 'token-aktif');
      ApiService.checkUnauthorized(401, Uri.parse(ApiConfig.authDeleteAccount), 'token-aktif');
      expect(triggered, 0);

      // Endpoint data terproteksi harus memicu handler 401 global
      ApiService.checkUnauthorized(401, Uri.parse(ApiConfig.lahan), 'token-aktif');
      expect(triggered, 1);
    } finally {
      ApiService.onUnauthorized = null;
    }
  });

  test('AuthProvider mendukung updateProfile, changePassword, dan deleteAccount', () async {
    final service = _FakeAccountApiService();
    final auth = AuthProvider(repository: AuthRepository(service: service));
    try {
      expect(await auth.login('petani@agro.id', 'sandi1234'), isTrue);
      expect(auth.isAuthenticated, isTrue);

      expect(await auth.updateProfile(nama: 'Petani Maju', nomorHp: '08123456789'), isTrue);
      expect(auth.userName, 'Petani Maju');
      expect(auth.userPhone, '08123456789');

      expect(
        await auth.changePassword(currentPassword: 'sandi1234', newPassword: 'sandibaru123'),
        isTrue,
      );

      expect(await auth.deleteAccount(password: 'sandibaru123'), isTrue);
      expect(auth.isAuthenticated, isFalse);
      expect(ApiService.currentToken, isNull);
    } finally {
      auth.dispose();
    }
  });
}

class _FakeAccountApiService extends ApiService {
  @override
  Future<http.Response> post(Uri uri, {Map<String, String>? headers, Object? body}) async {
    return http.Response(
      '{"data":{"id_pengguna":1,"nama":"Petani","email":"petani@agro.id","token":"tok-1"}}',
      200,
    );
  }

  @override
  Future<http.Response> put(Uri uri, {Map<String, String>? headers, Object? body}) async {
    if (uri.path.endsWith('/auth/profile')) {
      return http.Response(
        '{"message":"Profil diperbarui","data":{"id_pengguna":1,"nama":"Petani Maju","email":"petani@agro.id","nomor_hp":"08123456789"}}',
        200,
      );
    }
    return http.Response('{"message":"Kata sandi diperbarui","data":{"updated":true}}', 200);
  }

  @override
  Future<http.Response> delete(Uri uri, {Map<String, String>? headers, Object? body}) async {
    return http.Response('{"message":"Akun dihapus","data":{"deleted":true}}', 200);
  }
}
