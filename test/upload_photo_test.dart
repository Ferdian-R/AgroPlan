import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:agroplan/data/services/api_service.dart';
import 'package:agroplan/data/repositories/api_lahan_repository.dart';
import 'package:agroplan/domain/models/lahan.dart';
import 'package:http/http.dart' as http;

class OfflineMultipart extends http.MultipartRequest {
  OfflineMultipart(super.method, super.url);
  @override
  Future<http.StreamedResponse> send() async => throw http.ClientException('SocketException');
}

class OfflineApiService extends ApiService {
  @override
  http.MultipartRequest multipart(String method, Uri uri) => OfflineMultipart(method, uri);
}

void main() {
  test('gagal menambah lahan offline memberi pesan yang dapat dipahami', () async {
    final repository = ApiLahanRepository(service: OfflineApiService());
    await expectLater(
      repository.tambahLahan(const Lahan(idLahan: 1, namaLahan: 'Lahan', luasLahan: 1, lokasi: 'Padang')),
      throwsA(predicate((e) => e.toString().contains('memerlukan koneksi ke server') && !e.toString().contains('SocketException'))),
    );
  });
  test('foto laporan dikirim dengan tipe yang sesuai isinya', () async {
    final dir = await Directory.systemTemp.createTemp('agroplan-photo-test-');
    try {
      final png = File('${dir.path}/kamera');
      await png.writeAsBytes([137, 80, 78, 71, 13, 10, 26, 10]);
      final part = await const ApiService().fileFromPath('foto', png.path);
      expect(part.contentType.toString(), 'image/png');
      expect(part.field, 'foto');
      final invalid = File('${dir.path}/invalid');
      await invalid.writeAsString('bukan foto');
      await expectLater(const ApiService().fileFromPath('foto', invalid.path), throwsFormatException);
    } finally {
      await dir.delete(recursive: true);
    }
  });
}
