import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'dart:convert';

/// Penyimpanan sederhana untuk token JWT sesi login agar pengguna tidak perlu
/// login ulang setiap kali aplikasi ditutup (termasuk saat membuka notifikasi FCM).
class SessionStorage {
  const SessionStorage();

  static const String _tokenKey = 'agroplan_jwt_token';
  static const String _profileKey = 'agroplan_verified_session';
  static const FlutterSecureStorage _secure = FlutterSecureStorage();
  static Future<void> _pendingWrite = Future.value();

  Future<void> _serialize(Future<void> Function() action) {
    _pendingWrite = _pendingWrite.then((_) => action()).catchError((_) {});
    return _pendingWrite;
  }

  Future<void> saveToken(String token) => _serialize(() async {
    try {
      await _secure.write(key: _tokenKey, value: token);
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_tokenKey);
    } catch (_) {
      // Abaikan secara aman pada lingkungan tanpa plugin storage (misal unit test).
    }
  });

  Future<String?> readToken() async {
    try {
      await _pendingWrite;
      var token = await _secure.read(key: _tokenKey);
      if (token == null) {
        final prefs = await SharedPreferences.getInstance();
        token = prefs.getString(_tokenKey);
        if (token != null && token.isNotEmpty) {
          await _secure.write(key: _tokenKey, value: token);
          await prefs.remove(_tokenKey);
        }
      }
      if (token == null || token.trim().isEmpty) return null;
      return token;
    } catch (_) {
      return null;
    }
  }

  Future<void> clearToken() => _serialize(() async {
    try {
      await _secure.delete(key: _profileKey);
      await _secure.delete(key: _tokenKey);
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_tokenKey);
    } catch (_) {}
  });

  /// Simpan identitas yang terakhir diverifikasi server, terikat token dan server.
  Future<void> saveVerifiedSession(String token, String server, Map<String, dynamic> profile) => _serialize(() async {
    try {
      await _secure.write(key: _profileKey, value: jsonEncode({
        'token': token, 'server': server, 'profile': profile,
      }));
    } catch (_) {}
  });

  Future<Map<String, dynamic>?> readVerifiedSession(String token, String server) async {
    try {
      await _pendingWrite;
      final raw = await _secure.read(key: _profileKey);
      if (raw == null) return null;
      final value = jsonDecode(raw);
      if (value is! Map || value['token'] != token || value['server'] != server || value['profile'] is! Map) return null;
      final parts = token.split('.');
      if (parts.length != 3) return null;
      final payload = jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))));
      if (payload is! Map || payload['exp'] is! num || (payload['exp'] as num) <= DateTime.now().millisecondsSinceEpoch ~/ 1000) return null;
      return Map<String, dynamic>.from(value['profile'] as Map);
    } catch (_) { return null; }
  }
}
