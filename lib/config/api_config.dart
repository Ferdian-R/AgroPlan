import 'dart:io';
import 'package:flutter/foundation.dart';

/// Konfigurasi URL dan Endpoint REST API AgroPlan Backend.
class ApiConfig {
  ApiConfig._();

  /// IP komputer lokal saat terhubung ke Wi-Fi yang sama dengan HP fisik
  static const String _configuredUrl = String.fromEnvironment('API_BASE_URL');
  static const String _configuredGoogleServerClientId = String.fromEnvironment(
    'GOOGLE_SERVER_CLIENT_ID',
  );
  static const String _defaultGoogleWebClientId =
      '921428105862-ejdvs5po4ais52a1vrbe8fu0e77i1r85.apps.googleusercontent.com';

  static String get googleServerClientId =>
      _configuredGoogleServerClientId.isNotEmpty
          ? _configuredGoogleServerClientId
          : _defaultGoogleWebClientId;
  static const int _port = 3000;

  static String? _overrideBaseUrl;

  /// Mengatur custom base URL jika IP komputer berubah
  static void setBaseUrl(String url) {
    _overrideBaseUrl = url;
  }

  /// Base URL otomatis berdasarkan lingkungan eksekusi
  static String get baseUrl {
    if (_overrideBaseUrl != null && _overrideBaseUrl!.isNotEmpty) {
      return _overrideBaseUrl!;
    }

    if (_configuredUrl.isNotEmpty) return _configuredUrl;

    if (kIsWeb) {
      return 'http://localhost:$_port/api';
    }

    if (Platform.isAndroid) {
      // Perangkat fisik memakai --dart-define=API_BASE_URL=http://<IP>:3000/api.
      return 'http://10.0.2.2:$_port/api';
    }

    return 'http://localhost:$_port/api';
  }

  /// URL static untuk gambar/foto yang diunggah
  static String get uploadsUrl {
    final base = baseUrl.replaceAll('/api', '');
    return '$base/uploads';
  }

  // Endpoints
  static String get authLogin => '$baseUrl/auth/login';
  static String get authRegister => '$baseUrl/auth/register';
  static String get authVerifyEmail => '$baseUrl/auth/verify-email';
  static String get authResendOtp => '$baseUrl/auth/resend-otp';
  static String get authGoogle => '$baseUrl/auth/google';
  static String get authForgotPassword => '$baseUrl/auth/forgot-password';
  static String get authResetPassword => '$baseUrl/auth/reset-password';
  static String get authMe => '$baseUrl/auth/me';
  static String get authProfile => '$baseUrl/auth/profile';
  static String get authChangePassword => '$baseUrl/auth/change-password';
  static String get authDeleteAccount => '$baseUrl/auth/account';

  static String get lahan => '$baseUrl/lahan';
  static String get siklus => '$baseUrl/siklus';
  static String get laporan => '$baseUrl/laporan';
  static String get jadwal => '$baseUrl/jadwal';
  static String get estimasi => '$baseUrl/jadwal/estimasi';
  static String get panen => '$baseUrl/panen';

  // Push Notification FCM Endpoints
  static String get notifikasiRegisterDevice => '$baseUrl/notifikasi/register-device';
  static String get notifikasiUnregisterDevice => '$baseUrl/notifikasi/unregister-device';
  static String get notifikasiRiwayat => '$baseUrl/notifikasi/riwayat';
  static String get notifikasiStatus => '$baseUrl/notifikasi/status';
  static String get notifikasiSendTest => '$baseUrl/notifikasi/send-test';
}
