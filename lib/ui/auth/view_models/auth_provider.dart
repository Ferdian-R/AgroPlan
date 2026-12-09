import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:agroplan/data/repositories/auth_repository.dart';
import 'package:agroplan/data/services/api_service.dart';
import 'package:agroplan/data/services/fcm_service.dart';

/// Provider pengelola status autentikasi pengguna (Login, Register, Logout).
/// Terhubung ke REST API; kegagalan jaringan tidak membuat sesi palsu.
class AuthProvider extends ChangeNotifier {
  AuthProvider({AuthRepository? repository})
    : _repository = repository ?? AuthRepository();
  final AuthRepository _repository;
  bool _isLoading = false;
  bool _isAuthenticated = false;
  String? _userName;
  String? _userEmail;
  String? _userPhone;
  int? _userId;
  String? _errorMessage;

  bool get isLoading => _isLoading;
  bool get isAuthenticated => _isAuthenticated;
  String? get userName => _userName;
  String? get userEmail => _userEmail;
  String? get userPhone => _userPhone;
  int? get userId => _userId;
  String? get errorMessage => _errorMessage;

  /// Melakukan login pengguna ke REST API MySQL (POST /api/auth/login)
  Future<bool> login(String email, String password) async {
    ApiService.setToken(null);
    _isAuthenticated = false;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final response = await _repository.login(email, password);

      if (response.statusCode == 200) {
        final body = response.body;
        final userData = body['data'];
        final token = userData?['token'];
        if (token is! String || token.isEmpty) throw const FormatException('Token tidak tersedia');
        ApiService.setToken(token);
        _isAuthenticated = true;
        _userId = userData?['id_pengguna'] as int?;
        _userName = userData?['nama'] as String? ?? email.split('@').first;
        _userEmail = userData?['email'] as String? ?? email;
        _userPhone = userData?['nomor_hp'] as String?;
        _isLoading = false;
        notifyListeners();
        if (_userId != null) {
          unawaited(FcmService.syncDeviceForUser(_userId!));
        }
        return true;
      } else {
        final body = response.body;
        _errorMessage =
            body['message'] ?? 'Email atau kata sandi tidak sesuai.';
        _isLoading = false;
        notifyListeners();
        return false;
      }
    } catch (e) {
      debugPrint('AuthProvider.login: $e');
      _errorMessage = 'Gagal terhubung ke server. Silakan coba lagi.';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  /// Melakukan registrasi pengguna baru ke REST API MySQL (POST /api/auth/register)
  Future<bool> register({
    required String nama,
    required String email,
    required String noTelepon,
    required String password,
  }) async {
    ApiService.setToken(null);
    _isAuthenticated = false;
    _isLoading = true;
    _errorMessage = null;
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
        final userData = body['data'];
        final token = userData?['token'];
        if (token is! String || token.isEmpty) throw const FormatException('Token tidak tersedia');
        ApiService.setToken(token);
        _isAuthenticated = true;
        _userId = userData?['id_pengguna'] as int?;
        _userName = nama;
        _userEmail = email;
        _userPhone = noTelepon;
        _isLoading = false;
        notifyListeners();
        if (_userId != null) {
          unawaited(FcmService.syncDeviceForUser(_userId!));
        }
        return true;
      } else {
        final body = response.body;
        _errorMessage = body['message'] ?? 'Gagal melakukan pendaftaran.';
        _isLoading = false;
        notifyListeners();
        return false;
      }
    } catch (e) {
      debugPrint('AuthProvider.register: $e');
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
        final data = response.body['data'];
        if (data is Map) {
          _userId = data['id_pengguna'] as int? ?? _userId;
          _userName = data['nama'] as String? ?? _userName;
          _userEmail = data['email'] as String? ?? _userEmail;
          _userPhone = data['nomor_hp'] as String? ?? _userPhone;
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

  /// Keluar dari sesi aplikasi
  void logout() {
    final previousAuthHeaders = Map<String, String>.from(
      ApiService.authorizationHeaders,
    );
    ApiService.setToken(null);
    _isAuthenticated = false;
    _userId = null;
    _userName = null;
    _userEmail = null;
    _userPhone = null;
    _errorMessage = null;
    notifyListeners();
    unawaited(
      FcmService.unregisterDeviceOnLogout(
        authHeadersOverride: previousAuthHeaders,
      ),
    );
  }
}
