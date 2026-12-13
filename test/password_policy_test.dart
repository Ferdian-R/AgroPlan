import 'package:flutter_test/flutter_test.dart';
import 'package:agroplan/utils/validators.dart';

void main() {
  test('kata sandi baru wajib mengandung huruf kecil, besar, angka dan simbol', () {
    expect(Validators.newPassword('Contoh123!'), isNull);
    for (final value in ['contoh123!', 'CONTOH123!', 'Contoh!!!!', 'Contoh123']) {
      expect(Validators.newPassword(value), isNotNull);
    }
    expect(Validators.newPassword('Ab1!'), isNotNull);
    expect(Validators.newPassword('Ab1!${'x' * 69}'), isNotNull);
  });
}
