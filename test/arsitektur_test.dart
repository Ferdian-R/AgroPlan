import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:agroplan/data/repositories/auth_repository.dart';
import 'package:agroplan/data/repositories/api_lahan_repository.dart';
import 'package:agroplan/data/repositories/perawatan_repository.dart';
import 'package:agroplan/data/services/api_service.dart';
import 'package:agroplan/domain/models/jadwal_perawatan.dart';
import 'package:agroplan/domain/models/lahan.dart';
import 'package:agroplan/domain/models/laporan_kondisi.dart';
import 'package:agroplan/ui/auth/view_models/auth_provider.dart';
import 'package:agroplan/ui/laporan/view_models/laporan_provider.dart';
import 'package:agroplan/ui/perawatan/view_models/panen_provider.dart';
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
      '{"data":{"id_pengguna":7,"nama":"Petani","email":"a@b.id","token":"uji"}}',
      200,
    );
  }
}

class OfflineApiService extends ApiService {
  @override
  Future<http.Response> get(Uri uri) => Future.error(Exception('offline'));
}

class OfflineAuthService extends ApiService {
  @override
  Future<http.Response> post(Uri uri, {Map<String, String>? headers, Object? body}) => Future.error(Exception('offline'));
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
    'repository lahan melaporkan kegagalan saat API tidak tersedia',
    () async {
      final repository = ApiLahanRepository(service: OfflineApiService());
      await expectLater(repository.getDaftarLahan(), throwsException);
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
      vm.logout();
      vm.dispose();
    },
  );

  test('login offline ditolak dan token tidak dibagikan ke host lain', () async {
    ApiService.setToken('uji');
    expect(ApiService.headersForUrl('https://example.com/foto'), isEmpty);
    final vm = AuthProvider(repository: AuthRepository(service: OfflineAuthService()));
    expect(await vm.login('a@b.id', 'sandi'), isFalse);
    expect(vm.isAuthenticated, isFalse);
    expect(ApiService.authorizationHeaders, isEmpty);
    vm.dispose();
  });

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

  test('perubahan tanggal mengatur ulang jadwal Ditunda dan mempertahankan Selesai', () {
    final repo = PerawatanRepository();
    final tglAwal = DateTime(2026, 1, 1);
    repo.generateJadwalOtomatis(
      lahan: const Lahan(idLahan: 1, namaLahan: 'Sawah A', luasLahan: 1.0, komoditasUtama: 'Padi'),
      komoditas: 'Padi',
      tanggalTanam: tglAwal,
    );

    final jBelum = repo.jadwalList[0];
    final jDitunda = repo.jadwalList[1];
    final jSelesai = repo.jadwalList[2];
    final tanggalTundaPilihan = DateTime(2026, 2, 10);

    repo.tandaiDitunda(jDitunda.id, tanggalTundaPilihan);
    repo.tandaiSelesai(jSelesai.id);

    final tglBaru = DateTime(2026, 1, 10);
    repo.sesuaikanTanggalTanam(idLahan: 1, tanggalTanamBaru: tglBaru, komoditas: 'Padi');

    final updatedBelum = repo.jadwalList.firstWhere((j) => j.id == jBelum.id);
    final updatedDitunda = repo.jadwalList.firstWhere((j) => j.id == jDitunda.id);
    final updatedSelesai = repo.jadwalList.firstWhere((j) => j.id == jSelesai.id);

    expect(updatedBelum.tanggalPelaksanaan, equals(tglBaru.add(Duration(days: jBelum.hstPengingat!))));
    expect(updatedDitunda.status, equals(StatusPelaksanaan.belum));
    expect(updatedDitunda.tanggalDitunda, isNull);
    expect(updatedDitunda.tanggalPelaksanaan, equals(tglBaru.add(Duration(days: jDitunda.hstPengingat!))));
    expect(updatedSelesai.status, equals(StatusPelaksanaan.selesai));
    expect(updatedSelesai.tanggalPelaksanaan, equals(jSelesai.tanggalPelaksanaan));
    repo.dispose();
  });

  test('PRD 2.5.2 & FR-09/FR-14: estimasi null untuk komoditas tak dikenal & filter siklus bekerja', () async {
    expect(PanenProvider.estimasiPanen('Durian', 2.0), isNull);
    expect(PanenProvider.estimasiPanen('Padi', 0.5), closeTo(2.297, 0.001));

    final laporanProv = LaporanProvider(autoLoad: false);
    await laporanProv.tambahLaporan(
      LaporanKondisi(
        id: 1,
        idLahan: 1,
        idSiklus: 10,
        namaLahan: 'Sawah',
        tanggalLapor: DateTime(2026, 2, 1),
        jenisKondisi: 'Hama',
        catatan: 'Terlihat wereng ringan',
      ),
    );
    await laporanProv.tambahLaporan(
      LaporanKondisi(
        id: 2,
        idLahan: 1,
        idSiklus: 20,
        namaLahan: 'Sawah',
        tanggalLapor: DateTime(2026, 2, 2),
        jenisKondisi: 'Normal',
        catatan: 'Pertumbuhan sangat baik',
      ),
    );
    expect(laporanProv.filterByJenisKondisi('Semua', idSiklus: 10).length, equals(1));
    expect(laporanProv.filterByJenisKondisi('Semua', idSiklus: 20).length, equals(1));
    laporanProv.clearData();
    expect(laporanProv.laporanList, isEmpty);
  });
}
