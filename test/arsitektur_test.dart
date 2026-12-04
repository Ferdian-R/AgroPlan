import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:agroplan/data/repositories/auth_repository.dart';
import 'package:agroplan/data/repositories/api_lahan_repository.dart';
import 'package:agroplan/data/repositories/perawatan_repository.dart';
import 'package:agroplan/data/services/api_service.dart';
import 'package:agroplan/domain/models/lahan.dart';
import 'package:agroplan/ui/auth/view_models/auth_provider.dart';
import 'package:agroplan/ui/perawatan/view_models/perawatan_provider.dart';
import 'package:agroplan/routing/app_routes.dart';

class FakeApiService extends ApiService {
  Uri? lastUri;
  @override
  Future<http.Response> post(
    Uri uri, {
    Map<String, String>? headers,
    Object? body,
  }) async {
    lastUri = uri;
    return http.Response(
      '{"data":{"id_pengguna":7,"nama":"Petani","email":"a@b.id"}}',
      200,
    );
  }
}

class OfflineApiService extends ApiService {
  @override
  Future<http.Response> get(Uri uri) => Future.error(Exception('offline'));
}

void main() {
  test('rute utama dan referensi tersedia melalui lapisan presentasi', () {
    expect(
      AppRoutes.routes.keys,
      containsAll([
        '/splash',
        '/login',
        '/main',
        '/daftar-lahan',
        '/laporan-kondisi',
        '/jadwal-perawatan',
        '/riwayat-panen',
      ]),
    );
    expect(PerawatanProvider.daftarKomoditas.length, 6);
    expect(PerawatanProvider.templateKomoditas('padi'), isNotEmpty);
  });

  test(
    'repository lahan tetap menggunakan fallback saat API tidak tersedia',
    () async {
      final repository = ApiLahanRepository(service: OfflineApiService());
      final lahan = await repository.getDaftarLahan();
      expect(lahan, isNotEmpty);
    },
  );

  test(
    'ViewModel auth menerima hasil repository melalui service yang disuntikkan',
    () async {
      final service = FakeApiService();
      final vm = AuthProvider(repository: AuthRepository(service: service));
      expect(await vm.login('a@b.id', 'sandi'), isTrue);
      expect(vm.userId, 7);
      expect(vm.userName, 'Petani');
      expect(service.lastUri!.path, endsWith('/auth/login'));
      vm.dispose();
    },
  );

  test('dua ViewModel menerima perubahan dari repository jadwal yang sama', () {
    final repository = PerawatanRepository();
    final pertama = PerawatanProvider(repository: repository);
    final kedua = PerawatanProvider(repository: repository);
    var perubahan = 0;
    kedua.addListener(() => perubahan++);
    pertama.generateJadwalOtomatis(
      lahan: const Lahan(
        idLahan: 3,
        namaLahan: 'Sawah',
        luasLahan: 1,
        komoditasUtama: 'Padi',
      ),
      komoditas: 'Padi',
      tanggalTanam: DateTime(2026, 1, 1),
    );
    expect(pertama.jadwalList, isNotEmpty);
    expect(kedua.jadwalList.length, pertama.jadwalList.length);
    expect(perubahan, 1);
    pertama.dispose();
    kedua.dispose();
    repository.dispose();
  });
}
