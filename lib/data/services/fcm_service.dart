import 'dart:async';
import 'dart:convert';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:agroplan/config/api_config.dart';
import 'package:agroplan/data/services/api_service.dart';
import 'package:agroplan/domain/models/push_notification_message.dart';
import 'package:agroplan/firebase_options.dart';
import 'package:agroplan/ui/auth/view_models/auth_provider.dart';
import 'package:agroplan/ui/core/widgets/in_app_notification_banner.dart';
import 'package:agroplan/ui/lahan/view_models/lahan_provider.dart';
import 'package:agroplan/ui/lahan/widgets/daftar_siklus_screen.dart';
import 'package:agroplan/ui/laporan/widgets/tambah_laporan_screen.dart';
import 'package:agroplan/ui/perawatan/widgets/jadwal_list_screen.dart';

/// Background message handler top-level untuk FCM (kondisi background & terminated).
/// Wajib memiliki anotasi `@pragma('vm:entry-point')` agar tidak dihapus oleh tree-shaker.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  FirebaseOptions? options;
  try {
    options = DefaultFirebaseOptions.currentPlatform;
  } on UnsupportedError {
    options = null;
  }
  await FcmService.ensureFirebaseInitialized(options: options);
  debugPrint(
    '[FCM Background] Message diterima: id=${message.messageId}, type=${message.data['type']}',
  );
}

/// Layanan Firebase Cloud Messaging (FCM) AgroPlan berbasis Firebase Installation ID (FID).
///
/// Menggantikan seluruh sistem local notification sebelumnya dengan arsitektur push notification:
/// - Registrasi perangkat menggunakan `onRegistered` + `register()` (bukan `getToken()`).
/// - Sinkronisasi FID ke backend REST API MySQL (`POST /api/notifikasi/register-device`) dengan JWT Bearer token.
/// - Penanganan 3 kondisi aplikasi: Foreground (`onMessage`), Background (`onMessageOpenedApp`),
///   dan Terminated (`getInitialMessage()`).
/// - Navigasi aman berbasis payload (`planting`, `condition_report`, `maintenance`) dengan
///   validasi autentikasi, kepemilikan akun, dan pencegahan navigasi ganda.
class FcmService {
  FcmService._();

  static GlobalKey<NavigatorState>? navigatorKey;

  static bool _firebaseReady = false;
  static bool _messagingInitialized = false;
  static String? _currentFid;
  static int? _activeUserId;
  static AuthorizationStatus _permissionStatus = AuthorizationStatus.notDetermined;

  static PushNotificationMessage? _pendingNavigationMessage;
  static String? _lastNavigatedSignature;
  static DateTime? _lastNavigatedAt;

  static final Set<String> _recentForegroundSignatures = {};

  /// Stream listener yang disimpan agar tidak didaftarkan ganda
  static StreamSubscription<String>? _onRegisteredSub;
  static StreamSubscription<String>? _onUnregisteredSub;
  static StreamSubscription<RemoteMessage>? _onMessageSub;
  static StreamSubscription<RemoteMessage>? _onMessageOpenedAppSub;

  /// Daftar notifikasi foreground yang masuk pada sesi aktif (reaktif untuk UI Pusat Notifikasi)
  static final ValueNotifier<List<PushNotificationMessage>> foregroundNotifications =
      ValueNotifier<List<PushNotificationMessage>>([]);

  /// Status FID terkini agar UI Pusat Notifikasi dapat menampilkan status registrasi perangkat
  static final ValueNotifier<String?> currentFidNotifier = ValueNotifier<String?>(null);

  /// Status izin notifikasi terkini (reaktif untuk UI sesuai Modul 3.8)
  static final ValueNotifier<AuthorizationStatus> permissionStatusNotifier =
      ValueNotifier<AuthorizationStatus>(AuthorizationStatus.notDetermined);

  static http.Client? _httpClientOverride;

  static bool get isFirebaseReady => _firebaseReady;
  static bool get isInitialized => _messagingInitialized;
  static String? get currentFid => _currentFid;
  static int? get activeUserId => _activeUserId;
  static AuthorizationStatus get permissionStatus => _permissionStatus;
  static PushNotificationMessage? get pendingNavigationMessage =>
      _pendingNavigationMessage;

  static http.Client _getClient() => _httpClientOverride ?? http.Client();

  static Map<String, String> _jsonHeaders({Map<String, String>? authHeadersOverride}) {
    return {
      'Content-Type': 'application/json',
      ...(authHeadersOverride ?? ApiService.authorizationHeaders),
    };
  }

  /// Inisialisasi Firebase Core secara aman sebelum `runApp()`.
  static Future<bool> ensureFirebaseInitialized({FirebaseOptions? options}) async {
    if (_firebaseReady && Firebase.apps.isNotEmpty) {
      return true;
    }

    try {
      if (Firebase.apps.isEmpty) {
        if (options != null) {
          await Firebase.initializeApp(options: options);
        } else {
          await Firebase.initializeApp();
        }
      }
      _firebaseReady = true;
      return true;
    } catch (e) {
      _firebaseReady = false;
      debugPrint(
        '⚠️ Firebase belum terkonfigurasi ($e). Jalankan `flutterfire configure` dan tempatkan google-services.json di android/app/.',
      );
      return false;
    }
  }

  /// Inisialisasi lengkap FCM sebelum `runApp()`:
  /// 1. Inisialisasi Firebase Core.
  /// 2. Daftarkan background handler top-level.
  /// 3. Minta izin notifikasi (termasuk POST_NOTIFICATIONS Android 13+).
  /// 4. Pasang listener `onRegistered` & `onUnregistered` SEBELUM memanggil `register()`.
  /// 5. Pasang listener `onMessage`, `onMessageOpenedApp`, dan cek `getInitialMessage()`.
  static Future<void> init({FirebaseOptions? options}) async {
    if (_messagingInitialized) return;

    final ready = await ensureFirebaseInitialized(options: options);
    if (!ready) {
      return;
    }

    try {
      // Daftarkan background handler untuk kondisi background & terminated
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

      final messaging = FirebaseMessaging.instance;

      // Minta izin notifikasi (Android 13+ POST_NOTIFICATIONS & iOS)
      final settings = await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      _permissionStatus = settings.authorizationStatus;
      permissionStatusNotifier.value = settings.authorizationStatus;

      // 1. Pasang listener onRegistered SEBELUM memanggil register()
      await _onRegisteredSub?.cancel();
      _onRegisteredSub = messaging.onRegistered.listen(
        (String fid) {
          unawaited(_handleFidRegistered(fid));
        },
        onError: (Object error) {
          debugPrint('⚠️ Error pada stream onRegistered FCM: $error');
        },
      );

      // 2. Pasang listener onUnregistered untuk membersihkan FID di backend jika dicabut
      await _onUnregisteredSub?.cancel();
      _onUnregisteredSub = messaging.onUnregistered.listen(
        (String fid) {
          unawaited(_handleFidUnregistered(fid));
        },
        onError: (Object error) {
          debugPrint('⚠️ Error pada stream onUnregistered FCM: $error');
        },
      );

      // 3. Picu registrasi FID (tanpa menggunakan getToken() agar tidak bentrok)
      await messaging.register();

      // 4. Foreground handler
      await _onMessageSub?.cancel();
      _onMessageSub = FirebaseMessaging.onMessage.listen((RemoteMessage message) {
        final parsed = PushNotificationMessage.fromRemoteMessage(message);
        handleIncomingForegroundMessage(parsed);
      });

      // 5. Background (ketika notifikasi ditekan saat app di background)
      await _onMessageOpenedAppSub?.cancel();
      _onMessageOpenedAppSub =
          FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
        final parsed = PushNotificationMessage.fromRemoteMessage(message);
        handleOpenedNotificationMessage(parsed);
      });

      // 6. Terminated (ketika app dibuka dari kondisi mati total via notifikasi)
      final initialMessage = await messaging.getInitialMessage();
      if (initialMessage != null) {
        _pendingNavigationMessage =
            PushNotificationMessage.fromRemoteMessage(initialMessage);
      }

      _messagingInitialized = true;
    } catch (e) {
      debugPrint('⚠️ Gagal menginisialisasi FirebaseMessaging: $e');
    }
  }

  /// Menangani event FID baru atau perubahan FID dari `onRegistered`.
  static Future<void> _handleFidRegistered(String newFid) async {
    final cleanFid = newFid.trim();
    if (cleanFid.isEmpty) return;

    final previousFid = _currentFid;
    _currentFid = cleanFid;
    currentFidNotifier.value = cleanFid;
    debugPrint('✅ FCM FID terdaftar: $cleanFid');

    // Jika FID berubah dari FID sebelumnya, nonaktifkan FID lama di backend
    if (previousFid != null && previousFid != cleanFid) {
      await _sendUnregisterRequest(fid: previousFid);
    }

    // Jika sudah ada pengguna login, langsung sinkronkan ke backend
    if (_activeUserId != null) {
      await _sendRegisterRequest(fid: cleanFid);
    }
  }

  static Future<void> _handleFidUnregistered(String fid) async {
    final cleanFid = fid.trim();
    if (cleanFid.isEmpty) return;

    if (_currentFid == cleanFid) {
      _currentFid = null;
      currentFidNotifier.value = null;
    }
    await _sendUnregisterRequest(fid: cleanFid);
  }

  /// Menghubungkan FID perangkat aktif dengan akun pengguna yang baru login/register.
  static Future<bool> syncDeviceForUser(int idPengguna) async {
    _activeUserId = idPengguna;

    if (_currentFid == null && _firebaseReady) {
      try {
        await FirebaseMessaging.instance.register();
      } catch (e) {
        debugPrint('⚠️ Gagal memicu register() FID saat login: $e');
      }
    }

    if (_currentFid == null || _currentFid!.isEmpty) {
      return false;
    }
    return _sendRegisterRequest(fid: _currentFid!);
  }

  /// Melepas keterkaitan perangkat dengan akun pengguna saat logout.
  static Future<void> unregisterDeviceOnLogout({
    Map<String, String>? authHeadersOverride,
  }) async {
    final fid = _currentFid;
    _activeUserId = null;
    _pendingNavigationMessage = null;
    foregroundNotifications.value = [];
    InAppNotificationBanner.dismiss();

    if (fid != null && fid.isNotEmpty) {
      await _sendUnregisterRequest(
        fid: fid,
        authHeadersOverride: authHeadersOverride,
      );
    }
  }

  static Future<bool> _sendRegisterRequest({
    required String fid,
    Map<String, String>? authHeadersOverride,
  }) async {
    final headers = _jsonHeaders(authHeadersOverride: authHeadersOverride);
    if (!headers.containsKey('Authorization') && _httpClientOverride == null) {
      return false;
    }
    final client = _getClient();
    final shouldClose = _httpClientOverride == null;
    try {
      final response = await client
          .post(
            Uri.parse(ApiConfig.notifikasiRegisterDevice),
            headers: headers,
            body: json.encode({
              'fid': fid,
              'platform': _currentPlatformName(),
              'app_version': '1.0.0',
            }),
          )
          .timeout(const Duration(seconds: 5));

      return response.statusCode == 200 || response.statusCode == 201;
    } catch (e) {
      debugPrint('⚠️ Gagal sinkronisasi FID ke backend: $e');
      return false;
    } finally {
      if (shouldClose) client.close();
    }
  }

  static Future<bool> _sendUnregisterRequest({
    required String fid,
    Map<String, String>? authHeadersOverride,
  }) async {
    final headers = _jsonHeaders(authHeadersOverride: authHeadersOverride);
    if (!headers.containsKey('Authorization') && _httpClientOverride == null) {
      return false;
    }
    final client = _getClient();
    final shouldClose = _httpClientOverride == null;
    try {
      final response = await client
          .post(
            Uri.parse(ApiConfig.notifikasiUnregisterDevice),
            headers: headers,
            body: json.encode({
              'fid': fid,
            }),
          )
          .timeout(const Duration(seconds: 5));

      return response.statusCode == 200;
    } catch (e) {
      debugPrint('⚠️ Gagal unregister FID di backend: $e');
      return false;
    } finally {
      if (shouldClose) client.close();
    }
  }

  static String _currentPlatformName() {
    if (kIsWeb) return 'web';
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return 'android';
      case TargetPlatform.iOS:
        return 'ios';
      default:
        return defaultTargetPlatform.name;
    }
  }

  /// Menangani notifikasi yang masuk saat aplikasi berada di foreground.
  /// Menampilkan in-app banner sesuai desain AgroPlan tanpa notifikasi ganda.
  static void handleIncomingForegroundMessage(PushNotificationMessage msg) {
    final sig = msg.dedupSignature;
    if (_recentForegroundSignatures.contains(sig)) {
      return;
    }
    _recentForegroundSignatures.add(sig);
    if (_recentForegroundSignatures.length > 50) {
      _recentForegroundSignatures.remove(_recentForegroundSignatures.first);
    }

    // Validasi kepemilikan jika ada user aktif & payload menyertakan id_pengguna
    if (_activeUserId != null &&
        msg.idPengguna != null &&
        msg.idPengguna != _activeUserId) {
      debugPrint(
        '⚠️ Notifikasi foreground diabaikan karena milik akun lain (${msg.idPengguna} != $_activeUserId).',
      );
      return;
    }

    foregroundNotifications.value = [
      msg,
      ...foregroundNotifications.value.take(29),
    ];

    final overlay = navigatorKey?.currentState?.overlay;
    if (overlay != null) {
      InAppNotificationBanner.show(
        overlay: overlay,
        notification: msg,
        onOpen: () => handleOpenedNotificationMessage(msg),
      );
    }
  }

  /// Menangani notifikasi yang ditekan (dari foreground banner, background, maupun terminated).
  static bool handleOpenedNotificationMessage(PushNotificationMessage msg) {
    if (!msg.isValidType) {
      debugPrint('⚠️ Payload notifikasi memiliki type tidak dikenal: "${msg.type}"');
      return false;
    }

    // Cegah navigasi ganda dalam jendela 2 detik untuk pesan yang sama
    final sig = msg.dedupSignature;
    final now = DateTime.now();
    if (_lastNavigatedSignature == sig &&
        _lastNavigatedAt != null &&
        now.difference(_lastNavigatedAt!).inSeconds < 2) {
      return false;
    }

    final navState = navigatorKey?.currentState;
    final context = navigatorKey?.currentContext;
    if (navState == null || context == null) {
      _pendingNavigationMessage = msg;
      return false;
    }

    // Validasi autentikasi & kepemilikan data
    AuthProvider? authProvider;
    try {
      authProvider = context.read<AuthProvider>();
    } catch (_) {}

    if (authProvider != null) {
      if (!authProvider.isAuthenticated) {
        // Simpan hingga pengguna menyelesaikan login
        _pendingNavigationMessage = msg;
        return false;
      }

      if (msg.idPengguna != null &&
          authProvider.userId != null &&
          msg.idPengguna != authProvider.userId) {
        debugPrint(
          '⚠️ Navigasi ditolak: notifikasi untuk pengguna ${msg.idPengguna}, pengguna aktif ${authProvider.userId}.',
        );
        return false;
      }
    }

    // Validasi idLahan terhadap daftar lahan milik pengguna agar tidak terjadi crash dropdown/akses lintas akun
    int? validatedLahanId = msg.idLahan;
    try {
      final lahanProvider = context.read<LahanProvider>();
      if (validatedLahanId != null && lahanProvider.lahanList.isNotEmpty) {
        final exists = lahanProvider.lahanList
            .any((l) => l.idLahan == validatedLahanId);
        if (!exists) {
          validatedLahanId = null;
        }
      }
    } catch (_) {}

    _lastNavigatedSignature = sig;
    _lastNavigatedAt = now;
    _pendingNavigationMessage = null;

    switch (msg.type) {
      case PushNotificationType.planting:
        navState.push(
          MaterialPageRoute(
            builder: (_) => DaftarSiklusScreen(
              highlightedSiklusId: msg.idSiklus,
            ),
          ),
        );
        return true;

      case PushNotificationType.conditionReport:
        navState.push(
          MaterialPageRoute(
            builder: (_) => TambahLaporanScreen(
              initialLahanId: validatedLahanId,
              initialSiklusId: msg.idSiklus,
            ),
          ),
        );
        return true;

      case PushNotificationType.maintenance:
        navState.push(
          MaterialPageRoute(
            builder: (_) => JadwalListScreen(
              highlightedJadwalId: msg.idJadwal,
            ),
          ),
        );
        return true;

      default:
        return false;
    }
  }

  /// Mengeksekusi navigasi tertunda (misalnya dari kondisi terminated / setelah login).
  static bool consumePendingNavigation() {
    final pending = _pendingNavigationMessage;
    if (pending == null) return false;
    return handleOpenedNotificationMessage(pending);
  }

  /// Mengambil riwayat pengiriman push notification FCM milik pengguna terautentikasi dari backend.
  static Future<List<PushNotificationMessage>> fetchRiwayatNotifikasi() async {
    final headers = ApiService.authorizationHeaders;
    if (headers.isEmpty && _httpClientOverride == null) {
      return const [];
    }
    final client = _getClient();
    final shouldClose = _httpClientOverride == null;
    try {
      final uri = Uri.parse(ApiConfig.notifikasiRiwayat);
      final response = await client
          .get(uri, headers: headers)
          .timeout(const Duration(seconds: 5));
      if (response.statusCode != 200) return const [];
      final jsonBody = json.decode(response.body) as Map<String, dynamic>;
      final data = jsonBody['data'];
      if (data is! List) return const [];
      return data
          .whereType<Map<String, dynamic>>()
          .map(PushNotificationMessage.fromBackendJson)
          .toList();
    } catch (e) {
      debugPrint('⚠️ Gagal mengambil riwayat notifikasi FCM dari backend: $e');
      return const [];
    } finally {
      if (shouldClose) client.close();
    }
  }

  /// Memicu pengiriman notifikasi FCM uji coba melalui backend (bukan local notification).
  static Future<({bool success, String message})> kirimNotifikasiUjiViaBackend({
    required String type,
    int? idLahan,
    int? idSiklus,
    int? idJadwal,
    String? title,
    String? body,
  }) async {
    final headers = _jsonHeaders();
    if (!headers.containsKey('Authorization') && _httpClientOverride == null) {
      return (
        success: false,
        message: 'Silakan login terlebih dahulu untuk mengirim push notification uji coba.',
      );
    }
    final client = _getClient();
    final shouldClose = _httpClientOverride == null;
    try {
      final response = await client
          .post(
            Uri.parse(ApiConfig.notifikasiSendTest),
            headers: headers,
            body: json.encode({
              'type': type,
              'id_lahan': ?idLahan,
              'id_siklus': ?idSiklus,
              'id_jadwal': ?idJadwal,
              'title': ?title,
              'body': ?body,
            }),
          )
          .timeout(const Duration(seconds: 5));

      final jsonBody = json.decode(response.body) as Map<String, dynamic>;
      final msg = jsonBody['message']?.toString() ??
          (response.statusCode == 200
              ? 'Notifikasi FCM berhasil dikirim melalui backend.'
              : 'Gagal mengirim notifikasi FCM.');
      return (
        success: response.statusCode == 200 && jsonBody['success'] == true,
        message: msg,
      );
    } catch (e) {
      return (
        success: false,
        message: 'Tidak dapat menghubungi server backend untuk mengirim FCM: $e',
      );
    } finally {
      if (shouldClose) client.close();
    }
  }

  // ── Helper khusus pengujian (unit & widget test) ──

  @visibleForTesting
  static void setHttpClientForTesting(http.Client? client) {
    _httpClientOverride = client;
  }

  @visibleForTesting
  static Future<void> simulateFidRegisteredForTesting(String fid) async {
    await _handleFidRegistered(fid);
  }

  @visibleForTesting
  static void setPendingNotificationForTesting(PushNotificationMessage? msg) {
    _pendingNavigationMessage = msg;
  }

  @visibleForTesting
  static void resetForTesting() {
    _firebaseReady = false;
    _messagingInitialized = false;
    _currentFid = null;
    _activeUserId = null;
    _permissionStatus = AuthorizationStatus.notDetermined;
    permissionStatusNotifier.value = AuthorizationStatus.notDetermined;
    _pendingNavigationMessage = null;
    _lastNavigatedSignature = null;
    _lastNavigatedAt = null;
    _recentForegroundSignatures.clear();
    foregroundNotifications.value = [];
    currentFidNotifier.value = null;
    _httpClientOverride = null;
    InAppNotificationBanner.dismiss();
  }
}
