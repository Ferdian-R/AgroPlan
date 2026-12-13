import 'dart:async';

import 'package:agroplan/data/repositories/api_lahan_repository.dart';
import 'package:agroplan/data/repositories/lahan_repository.dart';
import 'package:agroplan/data/services/lahan_cache.dart';
import 'package:agroplan/domain/models/lahan.dart';
import 'package:agroplan/ui/lahan/view_models/lahan_provider.dart';
import 'package:flutter_test/flutter_test.dart';

const cachedLand = Lahan(idLahan: 1, namaLahan: 'Tersimpan', luasLahan: 1);
const serverLand = Lahan(idLahan: 2, namaLahan: 'Terbaru', luasLahan: 2);

class MemoryCache implements LahanCache {
  final data = <String, List<Lahan>>{};
  @override
  Future<List<Lahan>?> read(String account) async => data[account];
  @override
  Future<void> write(String account, List<Lahan> lahan) async => data[account] = lahan;
  @override
  Future<void> remove(String account) async { data.remove(account); }
}

class TestRepository extends MockLahanRepository {
  Future<List<Lahan>> Function() load = () async => [serverLand];
  @override
  Future<List<Lahan>> getDaftarLahan() => load();
  @override
  Future<bool> hapusLahan(int idLahan) async => true;
}

void main() {
  test('cache tampil sementara, lalu diganti dan disimpan dari server', () async {
    final cache = MemoryCache()..data['server|1'] = [cachedLand];
    final request = Completer<List<Lahan>>();
    final repository = TestRepository()..load = () => request.future;
    final provider = LahanProvider(repository: repository, cache: cache, autoLoad: false);
    provider.setCacheAccount('server|1');
    final loading = provider.loadDaftarLahan();
    await Future<void>.delayed(Duration.zero);
    expect(provider.lahanList.single.namaLahan, 'Tersimpan');
    expect(provider.usingCache, isTrue);
    request.complete([serverLand]);
    await loading;
    expect(provider.lahanList.single.namaLahan, 'Terbaru');
    expect(provider.usingCache, isFalse);
    expect(cache.data['server|1']!.single.namaLahan, 'Terbaru');
    provider.dispose();
  });

  test('cache dipisahkan antar akun dan ditandai saat server gagal', () async {
    final cache = MemoryCache()..data['server|1'] = [cachedLand];
    final repository = TestRepository()..load = () async => throw Exception('offline');
    final provider = LahanProvider(repository: repository, cache: cache, autoLoad: false);
    provider.setCacheAccount('server|1');
    await provider.loadDaftarLahan();
    expect(provider.usingCache, isTrue);
    provider.setCacheAccount('server|2');
    await provider.loadDaftarLahan();
    expect(provider.lahanList, isEmpty);
    expect(provider.errorMessage, isNotNull);
    provider.dispose();
  });

  test('sesi ditolak menghapus cache, bukan menampilkan data lama', () async {
    final cache = MemoryCache()..data['server|1'] = [cachedLand];
    final repository = TestRepository()..load = () async => throw const LahanSessionException();
    final provider = LahanProvider(repository: repository, cache: cache, autoLoad: false);
    provider.setCacheAccount('server|1');
    await provider.loadDaftarLahan();
    expect(provider.lahanList, isEmpty);
    expect(cache.data.containsKey('server|1'), isFalse);
    provider.dispose();
  });

  test('perubahan di server menghapus cache lama jika refresh gagal', () async {
    final cache = MemoryCache()..data['server|1'] = [cachedLand];
    final repository = TestRepository()..load = () async => throw Exception('offline');
    final provider = LahanProvider(repository: repository, cache: cache, autoLoad: false);
    provider.setCacheAccount('server|1');
    expect(await provider.hapusLahan(1), isTrue);
    expect(cache.data.containsKey('server|1'), isFalse);
    expect(provider.lahanList, isEmpty);
    provider.dispose();
  });
}
