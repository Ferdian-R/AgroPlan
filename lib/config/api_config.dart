import 'dart:io';
import 'package:flutter/foundation.dart';

class ApiConfig {
  ApiConfig._();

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

  static void setBaseUrl(String url) {
    _overrideBaseUrl = url;
  }

  static String get baseUrl {
    if (_overrideBaseUrl != null && _overrideBaseUrl!.isNotEmpty) {
      return _overrideBaseUrl!;
    }

    if (_configuredUrl.isNotEmpty) return _configuredUrl;

    if (kIsWeb) {
      return 'http://localhost:$_port/api';
    }

    if (Platform.isAndroid) {
      return 'http://10.0.2.2:$_port/api';
    }

    return 'http://localhost:$_port/api';
  }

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
  static String get panen => '$baseUrl/panen';

  static String get notifikasiRegisterDevice => '$baseUrl/notifikasi/register-device';
  static String get notifikasiUnregisterDevice => '$baseUrl/notifikasi/unregister-device';
  static String get notifikasiRiwayat => '$baseUrl/notifikasi/riwayat';
  static String get notifikasiSendTest => '$baseUrl/notifikasi/send-test';
}
