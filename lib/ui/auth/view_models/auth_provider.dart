import 'package:flutter/foundation.dart';
import 'package:agroplan/data/repositories/auth_repository.dart';

/// Provider pengelola status autentikasi pengguna (Login, Register, Logout).
/// Terhubung langsung ke REST API MySQL backend dengan fallback mode offline.
class AuthProvider extends ChangeNotifier {
  AuthProvider({AuthRepository? repository})
    : _repository = repository ?? AuthRepository();
  final AuthRepository _repository;
  bool _isLoading = false;
  bool _isAuthenticated = false;
  String? _userName;
  String? _userEmail;
  int? _userId;
  String? _errorMessage;

  bool get isLoading => _isLoading;
  bool get isAuthenticated => _isAuthenticated;
  String? get userName => _userName;
  String? get userEmail => _userEmail;
  int? get userId => _userId;
  String? get errorMessage => _errorMessage;

  /// Melakukan login pengguna ke REST API MySQL (POST /api/auth/login)
  Future<bool> login(String email, String password) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final response = await _repository.login(email, password);

      if (response.statusCode == 200) {
        final body = response.body;
        final userData = body['data'];
        _isAuthenticated = true;
        _userId = userData?['id_pengguna'] as int?;
        _userName = userData?['nama'] as String? ?? email.split('@').first;
        _userEmail = userData?['email'] as String? ?? email;
        _isLoading = false;
        notifyListeners();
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
      debugPrint('⚠️ AuthProvider.login fallback ke offline: $e');
      // Fallback offline agar demo tetap berjalan jika server backend mati
      _isAuthenticated = true;
      _userEmail = email;
      _userName = email.split('@').first;
      _isLoading = false;
      notifyListeners();
      return true;
    }
  }

  /// Melakukan registrasi pengguna baru ke REST API MySQL (POST /api/auth/register)
  Future<bool> register({
    required String nama,
    required String email,
    required String noTelepon,
    required String password,
  }) async {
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
        _isAuthenticated = true;
        _userId = userData?['id_pengguna'] as int?;
        _userName = nama;
        _userEmail = email;
        _isLoading = false;
        notifyListeners();
        return true;
      } else {
        final body = response.body;
        _errorMessage = body['message'] ?? 'Gagal melakukan pendaftaran.';
        _isLoading = false;
        notifyListeners();
        return false;
      }
    } catch (e) {
      debugPrint('⚠️ AuthProvider.register fallback ke offline: $e');
      // Fallback offline
      _isAuthenticated = true;
      _userName = nama;
      _userEmail = email;
      _isLoading = false;
      notifyListeners();
      return true;
    }
  }

  /// Keluar dari sesi aplikasi
  void logout() {
    _isAuthenticated = false;
    _userId = null;
    _userName = null;
    _userEmail = null;
    _errorMessage = null;
    notifyListeners();
  }
}
