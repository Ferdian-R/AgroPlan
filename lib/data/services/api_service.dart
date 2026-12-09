import 'package:http/http.dart' as http;
import 'package:agroplan/config/api_config.dart';

/// Membungkus transport HTTP; pemilihan endpoint dan fallback tetap di repository.
class ApiService {
  const ApiService();
  static String? _token;
  static void setToken(String? token) => _token = token;
  static Map<String, String> get authorizationHeaders =>
      _token == null ? {} : {'Authorization': 'Bearer $_token'};
  static Map<String, String> headersForUrl(String url) {
    final requested = Uri.tryParse(url);
    final base = Uri.tryParse(ApiConfig.baseUrl);
    if (requested == null || base == null || !requested.hasScheme || !base.hasScheme || requested.origin != base.origin) return {};
    return authorizationHeaders;
  }

  Future<http.Response> get(Uri uri) => http.get(uri, headers: authorizationHeaders);
  Future<http.Response> post(
    Uri uri, {
    Map<String, String>? headers,
    Object? body,
  }) => http.post(uri, headers: {...?headers, ...authorizationHeaders}, body: body);
  Future<http.Response> put(
    Uri uri, {
    Map<String, String>? headers,
    Object? body,
  }) => http.put(uri, headers: {...?headers, ...authorizationHeaders}, body: body);
  Future<http.Response> delete(Uri uri) => http.delete(uri, headers: authorizationHeaders);
  http.MultipartRequest multipart(String method, Uri uri) =>
      http.MultipartRequest(method, uri)..headers.addAll(authorizationHeaders);
  Future<http.MultipartFile> fileFromPath(String field, String path) =>
      http.MultipartFile.fromPath(field, path);
}
