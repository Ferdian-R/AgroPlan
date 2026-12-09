import 'dart:convert';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:agroplan/data/repositories/lahan_repository.dart';
import 'package:agroplan/data/repositories/siklus_repository.dart';
import 'package:agroplan/data/services/api_service.dart';
import 'package:agroplan/data/services/fcm_service.dart';
import 'package:agroplan/domain/models/push_notification_message.dart';
import 'package:agroplan/ui/auth/view_models/auth_provider.dart';
import 'package:agroplan/ui/lahan/view_models/lahan_provider.dart';
import 'package:agroplan/ui/lahan/view_models/siklus_provider.dart';
import 'package:agroplan/ui/lahan/widgets/daftar_siklus_screen.dart';
import 'package:agroplan/ui/laporan/view_models/laporan_provider.dart';
import 'package:agroplan/ui/laporan/widgets/tambah_laporan_screen.dart';
import 'package:agroplan/ui/perawatan/view_models/perawatan_provider.dart';
import 'package:agroplan/ui/perawatan/widgets/jadwal_list_screen.dart';

/// AuthProvider uji untuk mensimulasikan akun login & pergantian akun.
class _FakeAuthProvider extends AuthProvider {
  bool loggedIn;
  int? uid;

  _FakeAuthProvider({this.loggedIn = true, this.uid = 1});

  @override
  bool get isAuthenticated => loggedIn;

  @override
  int? get userId => uid;

  void setUser(int? newUid, {bool loggedIn = true}) {
    uid = newUid;
    this.loggedIn = loggedIn;
    notifyListeners();
  }
}

void main() {
  setUp(() {
    FcmService.resetForTesting();
    ApiService.setToken(null);
  });

  tearDown(() {
    ApiService.setToken(null);
  });

  group('FCM Payload Parsing & Validasi', () {
    test('Parsing RemoteMessage kombinasi notification + data untuk 3 tipe notifikasi', () {
      const msg = RemoteMessage(
        messageId: 'fcm-msg-001',
        notification: RemoteNotification(
          title: 'Pengingat Perawatan',
          body: 'Pemupukan susulan I jatuh tempo.',
        ),
        data: {
          'type': 'maintenance',
          'id_pengguna': '1',
          'id_lahan': '12',
          'id_siklus': '34',
          'id_jadwal': '56',
        },
      );

      final parsed = PushNotificationMessage.fromRemoteMessage(msg);
      expect(parsed.isValidType, isTrue);
      expect(parsed.type, equals(PushNotificationType.maintenance));
      expect(parsed.idPengguna, equals(1));
      expect(parsed.idLahan, equals(12));
      expect(parsed.idSiklus, equals(34));
      expect(parsed.idJadwal, equals(56));
      expect(parsed.title, equals('Pengingat Perawatan'));
      expect(parsed.dedupSignature, equals('mid:fcm-msg-001'));
    });

    test('Parsing riwayat notifikasi dari JSON backend', () {
      final parsed = PushNotificationMessage.fromBackendJson({
        'id_notifikasi': 7,
        'id_pengguna': 2,
        'tipe_notifikasi': 'planting',
        'id_lahan': 5,
        'id_siklus': 9,
        'tanggal_target': '2026-12-10',
        'judul': 'Pengingat Rencana Tanam: Padi',
        'isi': 'Hari ini tanggal rencana tanam Padi.',
        'status_pengiriman': 'sent',
        'fcm_message_id': 'projects/agroplan/messages/abc',
      });

      expect(parsed.isValidType, isTrue);
      expect(parsed.type, equals(PushNotificationType.planting));
      expect(parsed.idSiklus, equals(9));
      expect(parsed.statusPengiriman, equals('sent'));
    });
  });

  group('Registrasi FID, Perubahan FID, Logout, dan Kegagalan Jaringan', () {
    test('Registrasi FID dengan JWT header, pergantian FID, dan unregister saat logout', () async {
      final requests = <({String path, String? auth, Map<String, dynamic> body})>[];
      ApiService.setToken('jwt-test-token');

      FcmService.setHttpClientForTesting(
        MockClient((req) async {
          requests.add((
            path: req.url.path,
            auth: req.headers['Authorization'],
            body: json.decode(req.body) as Map<String, dynamic>,
          ));
          return http.Response(json.encode({'success': true}), 200);
        }),
      );

      // 1. Perangkat mendapat FID awal via onRegistered
      await FcmService.simulateFidRegisteredForTesting('fid-initial-111');
      expect(FcmService.currentFid, equals('fid-initial-111'));
      expect(requests, isEmpty); // Belum ada user login

      // 2. Pengguna 1 login -> FID tersinkron ke backend dengan JWT Bearer token
      final synced = await FcmService.syncDeviceForUser(1);
      expect(synced, isTrue);
      expect(requests.length, equals(1));
      expect(requests.last.path, endsWith('/notifikasi/register-device'));
      expect(requests.last.auth, equals('Bearer jwt-test-token'));
      expect(requests.last.body['fid'], equals('fid-initial-111'));

      // 3. FID berubah -> FID lama di-unregister, FID baru didaftarkan
      await FcmService.simulateFidRegisteredForTesting('fid-rotated-222');
      expect(FcmService.currentFid, equals('fid-rotated-222'));
      expect(requests.length, equals(3));
      expect(requests[1].path, endsWith('/notifikasi/unregister-device'));
      expect(requests[1].body['fid'], equals('fid-initial-111'));
      expect(requests[2].path, endsWith('/notifikasi/register-device'));
      expect(requests[2].body['fid'], equals('fid-rotated-222'));

      // 4. Logout -> FID dinonaktifkan untuk akun 1
      await FcmService.unregisterDeviceOnLogout(
        authHeadersOverride: ApiService.authorizationHeaders,
      );
      expect(FcmService.activeUserId, isNull);
      expect(requests.last.path, endsWith('/notifikasi/unregister-device'));
      expect(requests.last.body['fid'], equals('fid-rotated-222'));

      // 5. Login akun berbeda (pengguna 2) -> FID terhubung ke akun baru
      await FcmService.syncDeviceForUser(2);
      expect(requests.last.path, endsWith('/notifikasi/register-device'));
      expect(FcmService.activeUserId, equals(2));
    });

    test('Menangani kegagalan jaringan secara aman tanpa crash', () async {
      ApiService.setToken('jwt-test-token');
      FcmService.setHttpClientForTesting(
        MockClient((_) async => throw Exception('SocketException: Network down')),
      );

      await FcmService.simulateFidRegisteredForTesting('fid-offline-999');
      final synced = await FcmService.syncDeviceForUser(1);
      expect(synced, isFalse);

      final testRes = await FcmService.kirimNotifikasiUjiViaBackend(
        type: PushNotificationType.planting,
      );
      expect(testRes.success, isFalse);
      expect(testRes.message, contains('Tidak dapat menghubungi server backend'));
    });
  });

  group('Penanganan Foreground, Background, Terminated, dan Navigasi Payload', () {
    Future<GlobalKey<NavigatorState>> pumpAgroPlanHarness(
      WidgetTester tester, {
      required _FakeAuthProvider authProvider,
    }) async {
      final navKey = GlobalKey<NavigatorState>();
      FcmService.navigatorKey = navKey;

      late LahanProvider lahanProvider;
      late SiklusProvider siklusProvider;
      late LaporanProvider laporanProvider;
      final perawatanProvider = PerawatanProvider();

      await tester.runAsync(() async {
        lahanProvider = LahanProvider(repository: MockLahanRepository());
        siklusProvider = SiklusProvider(repository: MockSiklusRepository());
        laporanProvider = LaporanProvider();
        await Future.delayed(const Duration(milliseconds: 250));
      });

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
            ChangeNotifierProvider<LahanProvider>.value(value: lahanProvider),
            ChangeNotifierProvider<SiklusProvider>.value(value: siklusProvider),
            ChangeNotifierProvider<LaporanProvider>.value(value: laporanProvider),
            ChangeNotifierProvider<PerawatanProvider>.value(value: perawatanProvider),
          ],
          child: MaterialApp(
            navigatorKey: navKey,
            home: const Scaffold(body: Center(child: Text('Beranda Uji'))),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return navKey;
    }

    testWidgets(
      'Foreground menampilkan In-App Banner, mencegah duplikat, dan tombol Buka mengarah ke halaman tujuan',
      (tester) async {
        final auth = _FakeAuthProvider(loggedIn: true, uid: 1);
        await pumpAgroPlanHarness(tester, authProvider: auth);

        final msg = PushNotificationMessage(
          messageId: 'fg-001',
          type: PushNotificationType.planting,
          title: 'Pengingat Rencana Tanam: Padi',
          body: 'Hari ini waktunya tanam Padi di Sawah Utama.',
          idPengguna: 1,
          idLahan: 1,
          idSiklus: 101,
          receivedAt: DateTime.now(),
        );

        // Kirim 2 kali pesan identik -> hanya 1 yang masuk & ditampilkan
        FcmService.handleIncomingForegroundMessage(msg);
        FcmService.handleIncomingForegroundMessage(msg);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        expect(FcmService.foregroundNotifications.value.length, equals(1));
        expect(find.text('Pengingat Rencana Tanam: Padi'), findsOneWidget);
        expect(find.text('Buka'), findsOneWidget);

        // Tekan tombol Buka -> arahkan ke DaftarSiklusScreen
        await tester.tap(find.text('Buka'));
        await tester.pumpAndSettle();
        expect(find.byType(DaftarSiklusScreen), findsOneWidget);
      },
    );

    testWidgets(
      'Background tap mengarahkan condition_report -> TambahLaporanScreen & maintenance -> JadwalListScreen',
      (tester) async {
        final auth = _FakeAuthProvider(loggedIn: true, uid: 1);
        await pumpAgroPlanHarness(tester, authProvider: auth);

        final condMsg = PushNotificationMessage(
          messageId: 'bg-cond-1',
          type: PushNotificationType.conditionReport,
          title: 'Pengingat Laporan Kondisi',
          body: 'Belum ada laporan hari ini.',
          idPengguna: 1,
          idLahan: 1,
          idSiklus: 1,
          receivedAt: DateTime.now(),
        );

        final opened1 = FcmService.handleOpenedNotificationMessage(condMsg);
        expect(opened1, isTrue);
        // Cegah navigasi ganda pada tap berulang untuk pesan sama
        final openedDup = FcmService.handleOpenedNotificationMessage(condMsg);
        expect(openedDup, isFalse);

        await tester.pumpAndSettle();
        expect(find.byType(TambahLaporanScreen), findsOneWidget);

        // Navigasi maintenance
        final maintMsg = PushNotificationMessage(
          messageId: 'bg-maint-1',
          type: PushNotificationType.maintenance,
          title: 'Pengingat Perawatan',
          body: 'Pemupukan jatuh tempo.',
          idPengguna: 1,
          idLahan: 1,
          idSiklus: 1,
          idJadwal: 99,
          receivedAt: DateTime.now(),
        );

        final opened2 = FcmService.handleOpenedNotificationMessage(maintMsg);
        expect(opened2, isTrue);
        await tester.pumpAndSettle();
        expect(find.byType(JadwalListScreen), findsOneWidget);
      },
    );

    testWidgets(
      'Terminated initial message menunggu login & memblokir akses akun berbeda',
      (tester) async {
        final auth = _FakeAuthProvider(loggedIn: false, uid: null);
        await pumpAgroPlanHarness(tester, authProvider: auth);

        final terminatedMsg = PushNotificationMessage(
          messageId: 'term-001',
          type: PushNotificationType.planting,
          title: 'Pengingat Tanam Milik User 2',
          body: 'Jadwal tanam akun 2.',
          idPengguna: 2,
          idLahan: 2,
          idSiklus: 202,
          receivedAt: DateTime.now(),
        );

        FcmService.setPendingNotificationForTesting(terminatedMsg);

        // Belum login -> pending dipertahankan, belum navigasi
        expect(FcmService.consumePendingNavigation(), isFalse);
        expect(FcmService.pendingNavigationMessage, isNotNull);

        // Login sebagai akun 1 (bukan pemilik notifikasi) -> navigasi ditolak
        auth.setUser(1, loggedIn: true);
        expect(FcmService.consumePendingNavigation(), isFalse);
        await tester.pumpAndSettle();
        expect(find.byType(DaftarSiklusScreen), findsNothing);

        // Login sebagai akun 2 (pemilik sah) -> navigasi berhasil
        auth.setUser(2, loggedIn: true);
        expect(FcmService.consumePendingNavigation(), isTrue);
        await tester.pumpAndSettle();
        expect(find.byType(DaftarSiklusScreen), findsOneWidget);
      },
    );
  });
}
