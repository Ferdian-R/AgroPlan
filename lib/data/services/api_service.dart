import 'package:http/http.dart' as http;

/// Membungkus transport HTTP; pemilihan endpoint dan fallback tetap di repository.
class ApiService {
  const ApiService();

  Future<http.Response> get(Uri uri) => http.get(uri);
  Future<http.Response> post(
    Uri uri, {
    Map<String, String>? headers,
    Object? body,
  }) => http.post(uri, headers: headers, body: body);
  Future<http.Response> put(
    Uri uri, {
    Map<String, String>? headers,
    Object? body,
  }) => http.put(uri, headers: headers, body: body);
  Future<http.Response> delete(Uri uri) => http.delete(uri);
  http.MultipartRequest multipart(String method, Uri uri) =>
      http.MultipartRequest(method, uri);
  Future<http.MultipartFile> fileFromPath(String field, String path) =>
      http.MultipartFile.fromPath(field, path);
}
