import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:agroplan/data/services/api_service.dart';
import 'package:agroplan/data/repositories/api_lahan_repository.dart';
import 'package:agroplan/data/repositories/api_laporan_repository.dart';

class MissingResourceApi extends ApiService {
  @override
  Future<http.Response> delete(Uri uri, {Map<String, String>? headers, Object? body}) async => http.Response('{}', 404);
}

void main() {
  test('hapus ulang data yang tidak tersedia pada server menyelesaikan penghapusan lokal', () async {
    final api = MissingResourceApi();
    expect(await ApiLahanRepository(service: api).hapusLahan(1), isTrue);
    expect(await ApiLaporanRepository(service: api).hapusLaporan(1), isTrue);
  });
}
