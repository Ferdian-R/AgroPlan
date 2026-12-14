import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:agroplan/config/api_config.dart';
import 'package:agroplan/data/services/api_service.dart';

class AuthResponse {
  AuthResponse(this.statusCode, this.body);
  final int statusCode;
  final dynamic body;
}

class AuthRepository {
  AuthRepository({ApiService? service})
    : _service = service ?? const ApiService();
  final ApiService _service;

  static const Duration _timeout = Duration(seconds: 25);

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

  Future<AuthResponse> getProfile() async {
    final response = await _service
        .get(Uri.parse(ApiConfig.authMe))
        .timeout(_timeout);
    return AuthResponse(response.statusCode, _decodeBody(response));
  }

  Future<AuthResponse> updateProfile({
    required String nama,
    String? nomorHp,
  }) async {
    final trimmedPhone = nomorHp?.trim() ?? '';
    final response = await _service
        .put(
          Uri.parse(ApiConfig.authProfile),
          headers: {'Content-Type': 'application/json'},
          body: json.encode({
            'nama': nama.trim(),
            'nomor_hp': (trimmedPhone.isEmpty || trimmedPhone == '-') ? null : trimmedPhone,
          }),
        )
        .timeout(_timeout);
    return AuthResponse(response.statusCode, _decodeBody(response));
  }

  Future<AuthResponse> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final response = await _service
        .put(
          Uri.parse(ApiConfig.authChangePassword),
          headers: {'Content-Type': 'application/json'},
          body: json.encode({
            'current_password': currentPassword,
            'new_password': newPassword,
          }),
        )
        .timeout(_timeout);
    return AuthResponse(response.statusCode, _decodeBody(response));
  }

  Future<AuthResponse> deleteAccount({
    String? password,
    String? confirm,
  }) async {
    final response = await _service
        .delete(
          Uri.parse(ApiConfig.authDeleteAccount),
          headers: {'Content-Type': 'application/json'},
          body: json.encode({
            if (password != null && password.isNotEmpty) 'password': password,
            if (confirm != null && confirm.isNotEmpty) 'confirm': confirm,
          }),
        )
        .timeout(_timeout);
    return AuthResponse(response.statusCode, _decodeBody(response));
  }
}
