import 'package:agroplan/data/services/api_service.dart';

import 'dart:convert';

import 'package:agroplan/config/api_config.dart';

/// Respons yang sudah diurai untuk digunakan oleh ViewModel autentikasi.
class AuthResponse {
  AuthResponse(this.statusCode, this.body);
  final int statusCode;
  final dynamic body;
}

/// Permintaan autentikasi; fallback sesi tetap mengikuti perilaku semula.
class AuthRepository {
  AuthRepository({ApiService? service})
    : _service = service ?? const ApiService();
  final ApiService _service;

  Future<AuthResponse> login(String email, String password) async {
    final response = await _service
        .post(
          Uri.parse(ApiConfig.authLogin),
          headers: {'Content-Type': 'application/json'},
          body: json.encode({'email': email, 'password': password}),
        )
        .timeout(const Duration(seconds: 4));
    return AuthResponse(response.statusCode, json.decode(response.body));
  }

  Future<AuthResponse> register({
    required String nama,
    required String email,
    required String noTelepon,
    required String password,
  }) async {
    final response = await _service
        .post(
          Uri.parse(ApiConfig.authRegister),
          headers: {'Content-Type': 'application/json'},
          body: json.encode({
            'nama': nama,
            'email': email,
            'nomor_hp': noTelepon,
            'password': password,
          }),
        )
        .timeout(const Duration(seconds: 4));
    return AuthResponse(response.statusCode, json.decode(response.body));
  }

  /// Mengambil profil pengguna terautentikasi dari GET /api/auth/me
  Future<AuthResponse> getProfile() async {
    final response = await _service
        .get(Uri.parse(ApiConfig.authMe))
        .timeout(const Duration(seconds: 4));
    return AuthResponse(response.statusCode, json.decode(response.body));
  }
}
