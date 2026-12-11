import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:agroplan/config/api_config.dart';

/// Pengecualian terstruktur untuk kegagalan atau pembatalan Google Sign-In.
class GoogleAuthException implements Exception {
  const GoogleAuthException(this.message, {this.isCanceled = false});
  final String message;
  final bool isCanceled;

  @override
  String toString() => message;
}

/// Pembungkus layanan Google Sign-In untuk memperoleh ID Token terverifikasi.
class GoogleAuthService {
  GoogleAuthService();

  static Future<void>? _initFuture;

  Future<void> _ensureInitialized() {
    return _initFuture ??= GoogleSignIn.instance.initialize(
      serverClientId: ApiConfig.googleServerClientId.isEmpty
          ? null
          : ApiConfig.googleServerClientId,
    );
  }

  /// Memulai alur pilih akun Google/Gmail dan mengembalikan ID Token.
  Future<String> signInAndGetIdToken() async {
    try {
      await _ensureInitialized();
    } catch (e) {
      throw GoogleAuthException(
        'Konfigurasi Google Sign-In belum lengkap. Pastikan google-services.json sudah memiliki OAuth Client ($e).',
      );
    }

    if (!GoogleSignIn.instance.supportsAuthenticate()) {
      throw const GoogleAuthException(
        'Masuk dengan Google hanya didukung di perangkat Android/iOS/Web.',
      );
    }

    try {
      final account = await GoogleSignIn.instance.authenticate(
        scopeHint: const ['email', 'profile'],
      );
      final googleIdToken = account.authentication.idToken;
      if (googleIdToken == null || googleIdToken.isEmpty) {
        throw const GoogleAuthException(
          'ID Token Google tidak tersedia. Aktifkan Google Sign-In & tambahkan SHA-1 di Firebase Console lalu perbarui google-services.json.',
        );
      }

      // Sinkronkan juga sesi FirebaseAuth bila Firebase sudah aktif & provider Google siap.
      if (Firebase.apps.isNotEmpty) {
        try {
          final credential = GoogleAuthProvider.credential(
            idToken: googleIdToken,
          );
          await FirebaseAuth.instance.signInWithCredential(credential);
        } catch (e) {
          debugPrint('ℹ️ FirebaseAuth link dilewati (pakai Google ID Token langsung): $e');
        }
      }

      return googleIdToken;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled ||
          e.code == GoogleSignInExceptionCode.interrupted) {
        throw const GoogleAuthException(
          'Masuk dengan Google dibatalkan.',
          isCanceled: true,
        );
      }
      throw GoogleAuthException(
        e.description ?? 'Gagal masuk dengan akun Google (${e.code.name}).',
      );
    }
  }

  /// Membersihkan sesi Google Sign-In dan FirebaseAuth saat logout.
  Future<void> signOut() async {
    try {
      if (_initFuture != null) {
        await GoogleSignIn.instance.signOut();
      }
    } catch (e) {
      debugPrint('ℹ️ GoogleSignIn.signOut diabaikan: $e');
    }

    try {
      if (Firebase.apps.isNotEmpty) {
        await FirebaseAuth.instance.signOut();
      }
    } catch (e) {
      debugPrint('ℹ️ FirebaseAuth.signOut diabaikan: $e');
    }
  }
}
