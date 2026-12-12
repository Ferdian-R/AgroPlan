import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:agroplan/data/repositories/lahan_repository.dart';
import 'package:agroplan/domain/models/lahan.dart';
import 'package:agroplan/ui/lahan/view_models/lahan_provider.dart';

class DelayedLahanRepository extends MockLahanRepository {
  final result = Completer<List<Lahan>>();
  @override
  Future<List<Lahan>> getDaftarLahan() => result.future;
}

void main() {
  test('hasil permintaan akun lama tidak muncul setelah data dibersihkan', () async {
    final repository = DelayedLahanRepository();
    final provider = LahanProvider(repository: repository, autoLoad: false);
    final pending = provider.loadDaftarLahan();
    provider.clearData();
    repository.result.complete([const Lahan(idLahan: 1, namaLahan: 'Lahan akun lama', luasLahan: 1)]);
    await pending;
    expect(provider.lahanList, isEmpty);
    expect(provider.isLoading, isFalse);
    provider.dispose();
  });
}
