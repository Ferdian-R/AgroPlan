import 'package:http/http.dart' as http;
import 'dart:io';
import 'package:http_parser/http_parser.dart';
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
  Future<void> invalidateReadCache() async {}
  http.MultipartRequest multipart(String method, Uri uri) =>
      http.MultipartRequest(method, uri)..headers.addAll(authorizationHeaders);
  Future<http.MultipartFile> fileFromPath(String field, String path) async {
    final bytes = await File(path).readAsBytes();
    final String subtype;
    if (bytes.length >= 3 && bytes[0] == 0xff && bytes[1] == 0xd8 && bytes[2] == 0xff) {
      subtype = 'jpeg';
    } else if (bytes.length >= 8 && bytes[0] == 0x89 && bytes[1] == 0x50 && bytes[2] == 0x4e && bytes[3] == 0x47) {
      subtype = 'png';
    } else if (bytes.length >= 12 && bytes[0] == 0x52 && bytes[1] == 0x49 && bytes[2] == 0x46 && bytes[3] == 0x46 && bytes[8] == 0x57 && bytes[9] == 0x45 && bytes[10] == 0x42 && bytes[11] == 0x50) {
      subtype = 'webp';
    } else {
      throw const FormatException('Foto harus berformat JPEG, PNG, atau WebP.');
    }
    return http.MultipartFile.fromBytes(field, bytes,
        filename: 'foto.$subtype', contentType: MediaType('image', subtype));
  }
}
