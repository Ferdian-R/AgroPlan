import 'dart:async';
import 'dart:io';

import 'package:agroplan/config/api_config.dart';
import 'package:agroplan/data/services/api_cache_service.dart';
import 'package:agroplan/data/services/api_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

class MemorySnapshotStore implements ApiSnapshotStore {
  final data = <String, String>{};
  @override
  Future<String?> read(String account, String resource) async => data['$account/$resource'];
  @override
  Future<void> write(String account, String resource, String body) async { data['$account/$resource'] = body; }
  @override
  Future<void> clear(String account) async { data.removeWhere((key, _) => key.startsWith('$account/')); }
}

void main() {
  setUp(() => ApiService.setToken('test-token'));
  tearDown(() => ApiService.setToken(null));

  test('menyimpan respons empat fitur dan menggunakan cache saat jaringan gagal', () async {
    final store = MemorySnapshotStore();
    var online = true;
    final service = CachedApiService(store: store, fetch: (_) async {
      if (!online) throw const SocketException('offline');
      return http.Response('{"data":[{"id":1}]}', 200);
    })..setAccount('server|1');
    final urls = [ApiConfig.siklus, ApiConfig.jadwal, ApiConfig.laporan, ApiConfig.panen];
    for (final url in urls) {
      expect((await service.get(Uri.parse(url))).statusCode, 200);
    }
    online = false;
    for (final url in urls) {
      expect((await service.get(Uri.parse(url))).body, contains('"id":1'));
    }
    expect(service.staleResources.value, {'siklus', 'jadwal', 'laporan', 'panen'});
  });

  test('cache tidak dipakai lintas akun atau untuk URL berfilter', () async {
    final store = MemorySnapshotStore();
    final service = CachedApiService(store: store, fetch: (_) async => throw const SocketException('offline'))
      ..setAccount('server|1');
    await store.write('server|1', 'jadwal', '{"data":[]}');
    service.setAccount('server|2');
    await expectLater(service.get(Uri.parse(ApiConfig.jadwal)), throwsStateError);
    service.setAccount('server|1');
    await expectLater(service.get(Uri.parse('${ApiConfig.jadwal}?id_siklus=1')), throwsA(isA<SocketException>()));
  });

  test('401 tidak menggunakan cache dan menghapus snapshot akun', () async {
    final store = MemorySnapshotStore();
    await store.write('server|1', 'jadwal', '{"data":[]}');
    final service = CachedApiService(store: store, fetch: (_) async => http.Response('', 401))
      ..setAccount('server|1');
    expect((await service.get(Uri.parse(ApiConfig.jadwal))).statusCode, 401);
    expect(store.data, isEmpty);
    expect(service.staleResources.value, isEmpty);
  });

  test('hasil request dari akun lama tidak disimpan setelah ganti akun', () async {
    final store = MemorySnapshotStore();
    final pending = Completer<http.Response>();
    final service = CachedApiService(store: store, fetch: (_) => pending.future)
      ..setAccount('server|1');
    final result = service.get(Uri.parse(ApiConfig.siklus));
    service.setAccount('server|2');
    pending.complete(http.Response('{"data":[]}', 200));
    await result;
    expect(store.data, isEmpty);
  });

  test('invalidasi menghapus seluruh snapshot akun yang berelasi', () async {
    final store = MemorySnapshotStore();
    await store.write('server|1', 'siklus', '{}');
    await store.write('server|1', 'jadwal', '{}');
    await store.write('server|2', 'jadwal', '{}');
    final service = CachedApiService(store: store)..setAccount('server|1');
    await service.invalidate();
    expect(store.data, {'server|2/jadwal': '{}'});
  });
}
