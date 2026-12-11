import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:agroplan/config/api_config.dart';
import 'package:agroplan/data/services/api_service.dart';

/// Respons yang sudah diurai untuk digunakan oleh ViewModel autentikasi.
class AuthResponse {
  AuthResponse(this.statusCode, this.body);
  final int statusCode;
  final dynamic body;
}

/// Permintaan autentikasi ke REST API AgroPlan (Email/OTP, Google, Reset Password).
class AuthRepository {
  AuthRepository({ApiService? service})
    : _service = service ?? const ApiService();
  final ApiService _service;

  static const Duration _timeout = Duration(seconds: 15);

  dynamic _decodeBody(http.Response response) {
    if (response.body.isEmpty) return <String, dynamic>{};
    try {
      return json.decode(response.body);
    } catch (_) {
      return <String, dynamic>{
        'message': 'Respons server tidak valid (${response.statusCode}).',
      };
    }
  }

  Future<AuthResponse> login(String email, String password) async {
    final response = await _service
        .post(
          Uri.parse(ApiConfig.authLogin),
          headers: {'Content-Type': 'application/json'},
          body: json.encode({'email': email, 'password': password}),
        )
        .timeout(_timeout);
    return AuthResponse(response.statusCode, _decodeBody(response));
  }

  Future<AuthResponse> register({
    required String nama,
    required String email,
    required String noTelepon,
    required String password,
  }) async {
    final payload = <String, dynamic>{
      'nama': nama,
      'email': email,
      'password': password,
    };
    if (noTelepon.trim().isNotEmpty && noTelepon.trim() != '-') {
      payload['nomor_hp'] = noTelepon.trim();
    }

    final response = await _service
        .post(
          Uri.parse(ApiConfig.authRegister),
          headers: {'Content-Type': 'application/json'},
          body: json.encode(payload),
        )
        .timeout(_timeout);
    return AuthResponse(response.statusCode, _decodeBody(response));
  }

  Future<AuthResponse> verifyEmail({
    required String email,
    required String otp,
  }) async {
    final response = await _service
        .post(
          Uri.parse(ApiConfig.authVerifyEmail),
          headers: {'Content-Type': 'application/json'},
          body: json.encode({'email': email, 'otp': otp}),
        )
        .timeout(_timeout);
    return AuthResponse(response.statusCode, _decodeBody(response));
  }

  Future<AuthResponse> resendOtp({
    required String email,
    String tujuan = 'register',
  }) async {
    final response = await _service
        .post(
          Uri.parse(ApiConfig.authResendOtp),
          headers: {'Content-Type': 'application/json'},
          body: json.encode({'email': email, 'tujuan': tujuan}),
        )
        .timeout(_timeout);
    return AuthResponse(response.statusCode, _decodeBody(response));
  }

  Future<AuthResponse> loginWithGoogle({required String idToken}) async {
    final response = await _service
        .post(
          Uri.parse(ApiConfig.authGoogle),
          headers: {'Content-Type': 'application/json'},
          body: json.encode({'id_token': idToken}),
        )
        .timeout(_timeout);
    return AuthResponse(response.statusCode, _decodeBody(response));
  }

  Future<AuthResponse> forgotPassword({required String email}) async {
    final response = await _service
        .post(
          Uri.parse(ApiConfig.authForgotPassword),
          headers: {'Content-Type': 'application/json'},
          body: json.encode({'email': email}),
        )
        .timeout(_timeout);
    return AuthResponse(response.statusCode, _decodeBody(response));
  }

  Future<AuthResponse> resetPassword({
    required String email,
    required String otp,
    required String newPassword,
  }) async {
    final response = await _service
        .post(
          Uri.parse(ApiConfig.authResetPassword),
          headers: {'Content-Type': 'application/json'},
          body: json.encode({
            'email': email,
            'otp': otp,
            'new_password': newPassword,
          }),
        )
        .timeout(_timeout);
    return AuthResponse(response.statusCode, _decodeBody(response));
  }

  /// Mengambil profil pengguna terautentikasi dari GET /api/auth/me
  Future<AuthResponse> getProfile() async {
    final response = await _service
        .get(Uri.parse(ApiConfig.authMe))
        .timeout(_timeout);
    return AuthResponse(response.statusCode, _decodeBody(response));
  }
}
