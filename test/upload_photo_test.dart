import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:agroplan/data/services/api_service.dart';

void main() {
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
