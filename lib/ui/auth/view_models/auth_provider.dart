import 'dart:async';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart';
import 'package:agroplan/data/repositories/auth_repository.dart';
import 'package:agroplan/data/services/api_service.dart';
import 'package:agroplan/data/services/fcm_service.dart';
import 'package:agroplan/data/services/google_auth_service.dart';
import 'package:agroplan/data/services/session_storage.dart';
import 'package:agroplan/config/api_config.dart';

/// Provider pengelola status autentikasi pengguna (Login, Register + OTP, Google Sign-In, Reset Password, Logout).
/// Terhubung ke REST API; kegagalan jaringan tidak pernah membuat sesi palsu.
class AuthProvider extends ChangeNotifier {
  AuthProvider({
    AuthRepository? repository,
    GoogleAuthService? googleAuthService,
    SessionStorage? sessionStorage,
  }) : _repository = repository ?? AuthRepository(),
       _googleAuthService = googleAuthService ?? GoogleAuthService(),
       _sessionStorage = sessionStorage ?? const SessionStorage();

  final AuthRepository _repository;
  final GoogleAuthService _googleAuthService;
  final SessionStorage _sessionStorage;

  bool _isLoading = false;
  bool _isAuthenticated = false;
  int _sessionGeneration = 0;
  bool _isOfflineSession = false;
  String? _userName;
  String? _userEmail;
  String? _userPhone;
  String? _authProviderName;
  bool _emailVerified = false;
  int? _userId;
  String? _errorMessage;
  String? _infoMessage;
  String? _pendingVerificationEmail;
  bool _requiresEmailVerification = false;

  bool get isLoading => _isLoading;
  bool get isAuthenticated => _isAuthenticated;
  bool get isOfflineSession => _isOfflineSession;
  String? get userName => _userName;
  String? get userEmail => _userEmail;
  String? get userPhone => _userPhone;
  String? get authProviderName => _authProviderName;
  bool get emailVerified => _emailVerified;
  int? get userId => _userId;
  String? get errorMessage => _errorMessage;
  String? get infoMessage => _infoMessage;
  String? get pendingVerificationEmail => _pendingVerificationEmail;
  bool get requiresEmailVerification => _requiresEmailVerification;

  bool _verified(dynamic value, {bool fallback = true}) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    if (value is String) {
      if (value == '1' || value.toLowerCase() == 'true') return true;
      if (value == '0' || value.toLowerCase() == 'false') return false;
    }
    return fallback;
  }

  void _applyAuthenticatedSession(
    Map<dynamic, dynamic>? userData, {
    String? fallbackName,
    String? fallbackEmail,
    String? fallbackPhone,
  }) {
    final token = userData?['token'];
    if (token is! String || token.isEmpty) {
      throw const FormatException('Token tidak tersedia');
    }

    ApiService.setToken(token);
    unawaited(_sessionStorage.saveToken(token));
    _isAuthenticated = true;
    _isOfflineSession = false;
    _requiresEmailVerification = false;
    _pendingVerificationEmail = null;
    _userId = userData?['id_pengguna'] as int?;
    _userEmail = (userData?['email'] as String?) ?? fallbackEmail;
    _userName =
        (userData?['nama'] as String?) ??
        fallbackName ??
        (_userEmail?.split('@').first);
    _userPhone = (userData?['nomor_hp'] as String?) ?? fallbackPhone;
    _authProviderName = userData?['auth_provider'] as String? ?? 'local';
    _emailVerified = _verified(userData?['email_verified']);
    if (_userId != null) {
      unawaited(_sessionStorage.saveVerifiedSession(token, ApiConfig.baseUrl, {
        'id_pengguna': _userId, 'nama': _userName, 'email': _userEmail,
        'nomor_hp': _userPhone, 'auth_provider': _authProviderName,
        'email_verified': _emailVerified,
      }));
    }
    _isLoading = false;
    notifyListeners();

    if (_userId != null) {
      unawaited(FcmService.syncDeviceForUser(_userId!));
    }
  }

  String _extractErrorMessage(dynamic body, String fallback) {
    if (body is Map && body['message'] is String && (body['message'] as String).isNotEmpty) {
      return body['message'] as String;
    }
    return fallback;
  }

  /// Melakukan login pengguna ke REST API MySQL (POST /api/auth/login)
  Future<bool> login(String email, String password) async {
    _sessionGeneration++;
    ApiService.setToken(null);
    _isAuthenticated = false;
    _requiresEmailVerification = false;
    _pendingVerificationEmail = null;
    _isLoading = true;
    _errorMessage = null;
    _infoMessage = null;
    notifyListeners();

    try {
      final response = await _repository.login(email, password);

      if (response.statusCode == 200) {
        final body = response.body;
        final userData = body is Map ? body['data'] as Map<dynamic, dynamic>? : null;
        _applyAuthenticatedSession(userData, fallbackEmail: email);
        return true;
      }

      final body = response.body;
      if (response.statusCode == 403 &&
          body is Map &&
          body['code'] == 'EMAIL_NOT_VERIFIED') {
        _requiresEmailVerification = true;
        _pendingVerificationEmail = email.trim().toLowerCase();
      }
      _errorMessage = _extractErrorMessage(
        body,
        'Email atau kata sandi tidak sesuai.',
      );
      if (response.statusCode == 401 &&
          _errorMessage == 'Email atau kata sandi tidak sesuai.') {
        _errorMessage = 'Email atau kata sandi salah, atau akun belum terdaftar. '
            'Periksa kembali atau pilih Daftar untuk membuat akun.';
      }
      _isLoading = false;
      notifyListeners();
      return false;
    } catch (e) {
      debugPrint('AuthProvider.login: $e');
      _errorMessage = 'Gagal terhubung ke server. Silakan coba lagi.';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  /// Melakukan registrasi pengguna baru (mengirim OTP ke email atau langsung masuk jika server mengeluarkan token)
  Future<bool> register({
    required String nama,
    required String email,
    required String noTelepon,
    required String password,
  }) async {
    _sessionGeneration++;
    ApiService.setToken(null);
    _isAuthenticated = false;
    _requiresEmailVerification = false;
    _pendingVerificationEmail = null;
    _isLoading = true;
    _errorMessage = null;
    _infoMessage = null;
    notifyListeners();

    try {
      final response = await _repository.register(
        nama: nama,
        email: email,
        noTelepon: noTelepon,
        password: password,
      );

      if (response.statusCode == 201 || response.statusCode == 200) {
        final body = response.body;
        final userData = body is Map ? body['data'] as Map<dynamic, dynamic>? : null;

        if (userData?['requires_verification'] == true) {
          _requiresEmailVerification = true;
          _pendingVerificationEmail =
              (userData?['email'] as String?) ?? email.trim().toLowerCase();
          _infoMessage = _extractErrorMessage(
            body,
            'Kode OTP verifikasi telah dikirim ke email Anda.',
          );
          _isLoading = false;
          notifyListeners();
          return true;
        }

        _applyAuthenticatedSession(
          userData,
          fallbackName: nama,
          fallbackEmail: email,
          fallbackPhone: noTelepon,
        );
        return true;
      }

      _errorMessage = _extractErrorMessage(
        response.body,
        'Gagal melakukan pendaftaran.',
      );
      _isLoading = false;
      notifyListeners();
      return false;
    } catch (e) {
      debugPrint('AuthProvider.register: $e');
      _errorMessage = 'Gagal terhubung ke server. Silakan coba lagi.';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  /// Verifikasi OTP email hasil registrasi (POST /api/auth/verify-email)
  Future<bool> verifyEmail({
    required String email,
    required String otp,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    _infoMessage = null;
    notifyListeners();

    try {
      final response = await _repository.verifyEmail(email: email, otp: otp);
      if (response.statusCode == 200) {
        final body = response.body;
        final userData = body is Map ? body['data'] as Map<dynamic, dynamic>? : null;
        _applyAuthenticatedSession(userData, fallbackEmail: email);
        return true;
      }
      _errorMessage = _extractErrorMessage(
        response.body,
        'Kode OTP tidak valid.',
      );
      _isLoading = false;
      notifyListeners();
      return false;
    } catch (e) {
      debugPrint('AuthProvider.verifyEmail: $e');
      _errorMessage = 'Gagal terhubung ke server. Silakan coba lagi.';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  /// Mengirim ulang kode OTP (POST /api/auth/resend-otp)
  Future<bool> resendOtp({
    required String email,
    String tujuan = 'register',
  }) async {
    _isLoading = true;
    _errorMessage = null;
    _infoMessage = null;
    notifyListeners();

    try {
      final response = await _repository.resendOtp(email: email, tujuan: tujuan);
      if (response.statusCode == 200) {
        _infoMessage = _extractErrorMessage(
          response.body,
          'Kode OTP baru telah dikirim ke email Anda.',
        );
        _isLoading = false;
        notifyListeners();
        return true;
      }
      _errorMessage = _extractErrorMessage(
        response.body,
        'Gagal mengirim ulang kode OTP.',
      );
      _isLoading = false;
      notifyListeners();
      return false;
    } catch (e) {
      debugPrint('AuthProvider.resendOtp: $e');
      _errorMessage = 'Gagal terhubung ke server. Silakan coba lagi.';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  /// Masuk atau daftar menggunakan akun Google/Gmail (POST /api/auth/google)
  Future<bool> loginWithGoogle() async {
    _sessionGeneration++;
    ApiService.setToken(null);
    _isAuthenticated = false;
    _requiresEmailVerification = false;
    _pendingVerificationEmail = null;
    _isLoading = true;
    _errorMessage = null;
    _infoMessage = null;
    notifyListeners();

    try {
      final idToken = await _googleAuthService.signInAndGetIdToken();
      final response = await _repository.loginWithGoogle(idToken: idToken);
      if (response.statusCode == 200) {
        final body = response.body;
        final userData = body is Map ? body['data'] as Map<dynamic, dynamic>? : null;
        _applyAuthenticatedSession(userData);
        return true;
      }
      _errorMessage = _extractErrorMessage(
        response.body,
        'Gagal masuk menggunakan akun Google.',
      );
      _isLoading = false;
      notifyListeners();
      return false;
    } on GoogleAuthException catch (e) {
      _errorMessage = e.isCanceled ? null : e.message;
      _isLoading = false;
      notifyListeners();
      return false;
    } catch (e) {
      debugPrint('AuthProvider.loginWithGoogle: $e');
      _errorMessage = 'Gagal terhubung ke server. Silakan coba lagi.';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  /// Meminta kode OTP reset kata sandi (POST /api/auth/forgot-password)
  Future<bool> forgotPassword({required String email}) async {
    _isLoading = true;
    _errorMessage = null;
    _infoMessage = null;
    notifyListeners();

    try {
      final response = await _repository.forgotPassword(email: email);
      if (response.statusCode == 200) {
        _infoMessage = _extractErrorMessage(
          response.body,
          'Jika email terdaftar, kode OTP reset kata sandi telah dikirim.',
        );
        _isLoading = false;
        notifyListeners();
        return true;
      }
      _errorMessage = _extractErrorMessage(
        response.body,
        'Gagal mengirim permintaan reset kata sandi.',
      );
      _isLoading = false;
      notifyListeners();
      return false;
    } catch (e) {
      debugPrint('AuthProvider.forgotPassword: $e');
      _errorMessage = 'Gagal terhubung ke server. Silakan coba lagi.';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  /// Mengatur ulang kata sandi menggunakan OTP email (POST /api/auth/reset-password)
  Future<bool> resetPassword({
    required String email,
    required String otp,
    required String newPassword,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    _infoMessage = null;
    notifyListeners();

    try {
      final response = await _repository.resetPassword(
        email: email,
        otp: otp,
        newPassword: newPassword,
      );
      if (response.statusCode == 200) {
        _infoMessage = _extractErrorMessage(
          response.body,
          'Kata sandi berhasil diperbarui. Silakan masuk.',
        );
        _isLoading = false;
        notifyListeners();
        return true;
      }
      _errorMessage = _extractErrorMessage(
        response.body,
        'Gagal memperbarui kata sandi.',
      );
      _isLoading = false;
      notifyListeners();
      return false;
    } catch (e) {
      debugPrint('AuthProvider.resetPassword: $e');
      _errorMessage = 'Gagal terhubung ke server. Silakan coba lagi.';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  /// Menyegarkan profil pengguna dari GET /api/auth/me
  Future<bool> refreshProfile() async {
    if (!_isAuthenticated) return false;
    try {
      final response = await _repository.getProfile();
      if (response.statusCode == 200) {
        final data = response.body is Map ? response.body['data'] : null;
        if (data is Map) {
          _userId = data['id_pengguna'] as int? ?? _userId;
          _userName = data['nama'] as String? ?? _userName;
          _userEmail = data['email'] as String? ?? _userEmail;
          _userPhone = data['nomor_hp'] as String? ?? _userPhone;
          _authProviderName = data['auth_provider'] as String? ?? _authProviderName;
          _emailVerified = _verified(data['email_verified'], fallback: _emailVerified);
          _isOfflineSession = false;
          notifyListeners();
          return true;
        }
      }
      return false;
    } catch (e) {
      debugPrint('AuthProvider.refreshProfile: $e');
      return false;
    }
  }

  /// Memulihkan sesi login terakhir saat aplikasi dibuka kembali (auto-login).
  /// Memvalidasi token tersimpan ke GET /api/auth/me; jika kedaluwarsa, token dibersihkan.
  Future<bool> restoreSession() async {
    if (_isAuthenticated) return true;
    final generation = _sessionGeneration;

    String? savedToken;
    try {
      savedToken = await _sessionStorage.readToken().timeout(const Duration(seconds: 5));
    } catch (_) {
      // Penyimpanan yang lambat tidak boleh membuat layar pembuka macet.
      return false;
    }
    if (generation != _sessionGeneration) return false;
    if (savedToken == null) return false;

    ApiService.setToken(savedToken);
    var invalidToken = false;
    try {
      final response = await _repository.getProfile().timeout(const Duration(seconds: 20));
      if (generation != _sessionGeneration) return false;
      if (response.statusCode == 200) {
        final data = response.body is Map ? response.body['data'] : null;
        if (data is Map) {
          _userId = data['id_pengguna'] as int?;
          _userName = data['nama'] as String?;
          _userEmail = data['email'] as String?;
          _userPhone = data['nomor_hp'] as String?;
          _authProviderName = data['auth_provider'] as String? ?? 'local';
          _emailVerified = _verified(data['email_verified']);
          _isAuthenticated = true;
          _isOfflineSession = false;
          unawaited(_sessionStorage.saveVerifiedSession(savedToken, ApiConfig.baseUrl, Map<String, dynamic>.from(data)));
          notifyListeners();
          if (_userId != null) {
            unawaited(FcmService.syncDeviceForUser(_userId!));
          }
          return true;
        }
      }
      invalidToken = response.statusCode == 401 || response.statusCode == 403;
    } catch (e) {
      debugPrint('AuthProvider.restoreSession: $e');
      Map<String, dynamic>? cached;
      if (e is SocketException || e is TimeoutException || e is http.ClientException) {
        try {
          cached = await _sessionStorage.readVerifiedSession(savedToken, ApiConfig.baseUrl)
              .timeout(const Duration(seconds: 5));
        } catch (_) {
          // Sesi offline tidak dapat diverifikasi; biarkan pengguna masuk lagi.
        }
      }
      if (generation != _sessionGeneration) return false;
      if (cached != null && cached['id_pengguna'] is int) {
        _userId = cached['id_pengguna'] as int;
        _userName = cached['nama'] as String?;
        _userEmail = cached['email'] as String?;
        _userPhone = cached['nomor_hp'] as String?;
        _authProviderName = cached['auth_provider'] as String?;
        _emailVerified = _verified(cached['email_verified']);
        _isAuthenticated = true;
        _isOfflineSession = true;
        notifyListeners();
        return true;
      }
    }

    // Gangguan jaringan tidak membuktikan token tidak valid; jangan hapus sesi tersimpan.
    ApiService.setToken(null);
    _isAuthenticated = false;
    _isOfflineSession = false;
    if (invalidToken) {
      try { await _sessionStorage.clearToken().timeout(const Duration(seconds: 5)); } catch (_) {}
    }
    return false;
  }

  /// Memperbarui nama dan nomor telepon akun aktif (PUT /api/auth/profile)
  Future<bool> updateProfile({
    required String nama,
    String? nomorHp,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    _infoMessage = null;
    notifyListeners();

    try {
      final response = await _repository.updateProfile(nama: nama, nomorHp: nomorHp);
      if (response.statusCode == 200) {
        final data = response.body is Map ? response.body['data'] : null;
        if (data is Map) {
          _userName = data['nama'] as String? ?? nama.trim();
          _userPhone = data['nomor_hp'] as String?;
        } else {
          _userName = nama.trim();
          _userPhone = (nomorHp?.trim().isEmpty ?? true) ? null : nomorHp!.trim();
        }
        final activeToken = ApiService.currentToken;
        if (activeToken != null && _userId != null) {
          unawaited(_sessionStorage.saveVerifiedSession(activeToken, ApiConfig.baseUrl, {
            'id_pengguna': _userId,
            'nama': _userName,
            'email': _userEmail,
            'nomor_hp': _userPhone,
            'auth_provider': _authProviderName,
            'email_verified': _emailVerified,
          }));
        }
        _infoMessage = _extractErrorMessage(response.body, 'Profil berhasil diperbarui.');
        _isLoading = false;
        notifyListeners();
        return true;
      }
      _errorMessage = _extractErrorMessage(response.body, 'Gagal memperbarui profil.');
      _isLoading = false;
      notifyListeners();
      return false;
    } catch (e) {
      debugPrint('AuthProvider.updateProfile: $e');
      _errorMessage = 'Gagal terhubung ke server. Periksa koneksi Anda.';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  /// Mengganti kata sandi akun aktif (PUT /api/auth/change-password)
  Future<bool> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    _infoMessage = null;
    notifyListeners();

    try {
      final response = await _repository.changePassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
      );
      if (response.statusCode == 200) {
        _infoMessage = _extractErrorMessage(response.body, 'Kata sandi berhasil diperbarui.');
        _isLoading = false;
        notifyListeners();
        return true;
      }
      _errorMessage = _extractErrorMessage(response.body, 'Gagal memperbarui kata sandi.');
      _isLoading = false;
      notifyListeners();
      return false;
    } catch (e) {
      debugPrint('AuthProvider.changePassword: $e');
      _errorMessage = 'Gagal terhubung ke server. Periksa koneksi Anda.';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  /// Menghapus akun aktif secara permanen (DELETE /api/auth/account)
  Future<bool> deleteAccount({
    String? password,
    String? confirm,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    _infoMessage = null;
    notifyListeners();

    try {
      final response = await _repository.deleteAccount(
        password: password,
        confirm: confirm,
      );
      if (response.statusCode == 200) {
        _isLoading = false;
        logout();
        return true;
      }
      _errorMessage = _extractErrorMessage(response.body, 'Gagal menghapus akun.');
      _isLoading = false;
      notifyListeners();
      return false;
    } catch (e) {
      debugPrint('AuthProvider.deleteAccount: $e');
      _errorMessage = 'Gagal terhubung ke server. Periksa koneksi Anda.';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  /// Keluar dari sesi aplikasi
  void logout() {
    _sessionGeneration++;
    final previousAuthHeaders = Map<String, String>.from(
      ApiService.authorizationHeaders,
    );
    ApiService.setToken(null);
    unawaited(_sessionStorage.clearToken());
    _isAuthenticated = false;
    _isOfflineSession = false;
    _requiresEmailVerification = false;
    _pendingVerificationEmail = null;
    _userId = null;
    _userName = null;
    _userEmail = null;
    _userPhone = null;
    _authProviderName = null;
    _emailVerified = false;
    _errorMessage = null;
    _infoMessage = null;
    notifyListeners();
    unawaited(
      FcmService.unregisterDeviceOnLogout(
        authHeadersOverride: previousAuthHeaders,
      ),
    );
    unawaited(_googleAuthService.signOut());
  }
}
