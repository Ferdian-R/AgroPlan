import 'package:shared_preferences/shared_preferences.dart';

/// Penyimpanan sederhana untuk token JWT sesi login agar pengguna tidak perlu
/// login ulang setiap kali aplikasi ditutup (termasuk saat membuka notifikasi FCM).
class SessionStorage {
  const SessionStorage();

  static const String _tokenKey = 'agroplan_jwt_token';

  Future<void> saveToken(String token) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_tokenKey, token);
    } catch (_) {
      // Abaikan secara aman pada lingkungan tanpa plugin storage (misal unit test).
    }
  }

  Future<String?> readToken() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString(_tokenKey);
      if (token == null || token.trim().isEmpty) return null;
      return token;
    } catch (_) {
      return null;
    }
  }

  Future<void> clearToken() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_tokenKey);
    } catch (_) {}
  }
}
