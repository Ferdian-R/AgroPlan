import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:agroplan/data/repositories/lahan_repository.dart';
import 'package:agroplan/data/repositories/siklus_repository.dart';
import 'package:agroplan/domain/models/lahan.dart';
import 'package:agroplan/domain/models/siklus_tanam.dart';
import 'package:agroplan/ui/lahan/view_models/lahan_provider.dart';
import 'package:agroplan/ui/perawatan/view_models/perawatan_provider.dart';
import 'package:agroplan/ui/lahan/view_models/siklus_provider.dart';
import 'package:agroplan/ui/notifikasi/widgets/pusat_notifikasi_screen.dart';
import 'package:agroplan/data/services/notification_service.dart';
import 'package:agroplan/utils/validators.dart';

void main() {
  group('Validators - Workflow Tambah Lahan Baru (FR-01)', () {
    test('positiveNumber: memvalidasi format angka luas lahan positif', () {
      expect(Validators.positiveNumber(null, fieldName: 'Luas'), equals('Luas wajib diisi'));
      expect(Validators.positiveNumber('', fieldName: 'Luas'), equals('Luas wajib diisi'));
      expect(Validators.positiveNumber('abc', fieldName: 'Luas'), equals('Luas harus berupa angka lebih dari 0'));
      expect(Validators.positiveNumber('0', fieldName: 'Luas'), equals('Luas harus berupa angka lebih dari 0'));
      expect(Validators.positiveNumber('-1.5', fieldName: 'Luas'), equals('Luas harus berupa angka lebih dari 0'));

      // Format desimal titik dan koma valid
      expect(Validators.positiveNumber('0.5', fieldName: 'Luas'), isNull);
      expect(Validators.positiveNumber('1,2', fieldName: 'Luas'), isNull);
      expect(Validators.positiveNumber('10', fieldName: 'Luas'), isNull);
    });

    test('minLength: nama lahan dan lokasi minimal 3 karakter', () {
      expect(Validators.minLength('ab', 3, fieldName: 'Nama lahan'), equals('Nama lahan minimal 3 karakter'));
      expect(Validators.minLength('Lahan Jagung', 3, fieldName: 'Nama lahan'), isNull);
      expect(Validators.minLength('Pd', 3, fieldName: 'Lokasi'), equals('Lokasi minimal 3 karakter'));
      expect(Validators.minLength('Padang', 3, fieldName: 'Lokasi'), isNull);
    });

    test('requiredDropdown: komoditas wajib dipilih', () {
      expect(Validators.requiredDropdown(null, fieldName: 'Komoditas'), equals('Komoditas wajib dipilih'));
      expect(Validators.requiredDropdown('Padi', fieldName: 'Komoditas'), isNull);
    });
  });

  group('Modul 1: Manajemen Lahan (FR-01 s.d. FR-04)', () {
    test('FR-01 & FR-02: Format luas, chipText, dan profil model Lahan', () {
      final lahan = Lahan(
        idLahan: 10,
        namaLahan: 'Lahan Cabai Timur',
        luasLahan: 0.75,
        komoditasUtama: 'Cabai Merah',
        lokasi: 'Padang Pariaman',
        tanggalDibuat: DateTime.now(),
      );

      expect(lahan.luasFormatted, equals('0,75 ha'));
      expect(lahan.chipText, equals('0,75 ha • Cabai Merah'));
      expect(lahan.lokasi, equals('Padang Pariaman'));
    });

    test('FR-01: LahanProvider tambahLahan menambahkan item baru ke state', () async {
      final repo = MockLahanRepository();
      final provider = LahanProvider(repository: repo);

      await Future.delayed(const Duration(milliseconds: 350));
      final initialCount = provider.lahanList.length;

      final lahanBaru = Lahan(
        idLahan: 99,
        namaLahan: 'Lahan Jagung Baru',
        luasLahan: 1.5,
        komoditasUtama: 'Jagung',
        lokasi: 'Kab. Solok',
        tanggalDibuat: DateTime.now(),
      );

      final success = await provider.tambahLahan(lahanBaru);
      expect(success, isTrue);
      expect(provider.lahanList.length, equals(initialCount + 1));
      expect(provider.lahanList.any((l) => l.idLahan == 99), isTrue);
    });

    test('FR-03: LahanProvider updateLahan memperbarui data lahan yang ada', () async {
      final repo = MockLahanRepository();
      final provider = LahanProvider(repository: repo);

      await Future.delayed(const Duration(milliseconds: 350));
      final lahanLama = provider.lahanList.first;

      final lahanUpdate = lahanLama.copyWith(
        namaLahan: 'Lahan Utama Diperbarui',
        luasLahan: 1.25,
      );

      final success = await provider.updateLahan(lahanUpdate);
      expect(success, isTrue);

      final updated = provider.lahanList.firstWhere((l) => l.idLahan == lahanLama.idLahan);
      expect(updated.namaLahan, equals('Lahan Utama Diperbarui'));
      expect(updated.luasLahan, equals(1.25));
    });

    test('FR-04: LahanProvider hapusLahan menghapus data lahan dari state', () async {
      final repo = MockLahanRepository();
      final provider = LahanProvider(repository: repo);

      await Future.delayed(const Duration(milliseconds: 350));
      final countBefore = provider.lahanList.length;
      final targetId = provider.lahanList.first.idLahan;

      final success = await provider.hapusLahan(targetId);
      expect(success, isTrue);
      expect(provider.lahanList.length, equals(countBefore - 1));
      expect(provider.lahanList.any((l) => l.idLahan == targetId), isFalse);
    });
  });

  group('Modul 1: Siklus Tanam (FR-05)', () {
    test('SiklusTanam model menghitung HST dan formattedTanggalTanam dengan benar', () {
      final tanamTgl = DateTime.now().subtract(const Duration(days: 10));
      final siklus = SiklusTanam(
        idSiklus: 1,
        idLahan: 1,
        namaLahan: 'Lahan Utama',
        komoditas: 'Padi',
        tanggalRencanaTanam: tanamTgl,
        statusSiklus: 'Berjalan',
      );

      expect(siklus.isBerjalan, isTrue);
      expect(siklus.hst, equals(10));
      expect(siklus.komoditas, equals('Padi'));
    });

    test('FR-05: Menambahkan siklus tanam baru memicu pembuatan jadwal otomatis', () async {
      final siklusRepo = MockSiklusRepository();
      final siklusProvider = SiklusProvider(repository: siklusRepo);
      final perawatanProvider = PerawatanProvider();

      await Future.delayed(const Duration(milliseconds: 250));

      final dummyLahan = Lahan(
        idLahan: 50,
        namaLahan: 'Lahan Kedelai Barat',
        luasLahan: 0.8,
        komoditasUtama: 'Belum Ditanami',
        lokasi: 'Kab. Agam',
      );

      final siklusBaru = SiklusTanam(
        idSiklus: 99,
        idLahan: 50,
        namaLahan: dummyLahan.namaLahan,
        komoditas: 'Kedelai',
        tanggalRencanaTanam: DateTime.now(),
        statusSiklus: 'Berjalan',
      );

      final success = await siklusProvider.tambahSiklus(
        siklus: siklusBaru,
        lahan: dummyLahan,
        buatJadwal: perawatanProvider.generateJadwalOtomatis,
      );

      expect(success, isTrue);
      expect(siklusProvider.siklusList.any((s) => s.idSiklus == 99), isTrue);

      // Verifikasi jadwal perawatan otomatis ter-generate di PerawatanProvider (FR-13)
      final jadwalLahanIni = perawatanProvider.jadwalList.where((j) => j.idLahan == 50).toList();
      expect(jadwalLahanIni.isNotEmpty, isTrue);
      expect(jadwalLahanIni.first.komoditas, equals('Kedelai'));
    });

    test('FR-05: 1 Lahan dapat memiliki beberapa siklus tanam aktif (tumpang sari / aneka komoditas)', () async {
      final siklusRepo = MockSiklusRepository();
      final siklusProvider = SiklusProvider(repository: siklusRepo);

      await Future.delayed(const Duration(milliseconds: 250));

      // Lahan ID 1 di mock sudah memiliki siklus aktif Padi
      expect(siklusProvider.getDaftarSiklusAktif(1).length, equals(1));
      expect(siklusProvider.getDaftarSiklusAktif(1).first.komoditas, equals('Padi'));

      // Tambahkan siklus baru untuk komoditas Jagung di Lahan ID 1 yang sama
      final siklusTambahan = SiklusTanam(
        idSiklus: 101,
        idLahan: 1, // Lahan Utama
        namaLahan: 'Lahan Utama',
        komoditas: 'Jagung',
        tanggalRencanaTanam: DateTime.now(),
        statusSiklus: 'Berjalan',
      );

      final success = await siklusProvider.tambahSiklus(siklus: siklusTambahan);
      expect(success, isTrue);

      // Verifikasi kedua siklus aktif berjalan di lahan yang sama
      final siklusAktifLahan1 = siklusProvider.getDaftarSiklusAktif(1);
      expect(siklusAktifLahan1.length, equals(2));
      expect(siklusAktifLahan1.any((s) => s.komoditas == 'Padi'), isTrue);
      expect(siklusAktifLahan1.any((s) => s.komoditas == 'Jagung'), isTrue);
    });

    test('FR-13: Memperbarui tanggal tanam pada siklus aktif otomatis menyesuaikan jadwal belum selesai', () async {
      final siklusRepo = MockSiklusRepository();
      final siklusProvider = SiklusProvider(repository: siklusRepo);
      final perawatanProvider = PerawatanProvider();

      await Future.delayed(const Duration(milliseconds: 250));

      final dummyLahan = Lahan(
        idLahan: 60,
        namaLahan: 'Lahan Jagung Timur',
        luasLahan: 1.0,
        komoditasUtama: 'Belum Ditanami',
      );

      final tglTanamAwal = DateTime(2026, 11, 1);
      final siklusBaru = SiklusTanam(
        idSiklus: 201,
        idLahan: 60,
        namaLahan: dummyLahan.namaLahan,
        komoditas: 'Jagung',
        tanggalRencanaTanam: tglTanamAwal,
        statusSiklus: 'Berjalan',
      );

      await siklusProvider.tambahSiklus(
        siklus: siklusBaru,
        lahan: dummyLahan,
        buatJadwal: perawatanProvider.generateJadwalOtomatis,
      );

      // Ambil satu jadwal dan selesaikan
      final jadwalPertama = perawatanProvider.jadwalList.firstWhere((j) => j.idLahan == 60);
      perawatanProvider.tandaiSelesai(jadwalPertama.id);

      // Update tanggal tanam siklus menjadi 10 November 2026
      final tglTanamBaru = DateTime(2026, 11, 10);
      final updateSuccess = await siklusProvider.updateTanggalTanam(
        idSiklus: 201,
        idLahan: 60,
        tanggalBaru: tglTanamBaru,
        sesuaikanJadwal: perawatanProvider.sesuaikanTanggalTanam,
      );

      expect(updateSuccess, isTrue);

      // Pastikan jadwal yang belum selesai disesuaikan ke tanggal baru + HST
      final jadwalBelum = perawatanProvider.jadwalList
          .where((j) => j.idLahan == 60 && j.id != jadwalPertama.id)
          .toList();
      for (final j in jadwalBelum) {
        expect(j.tanggalPelaksanaan, equals(tglTanamBaru.add(Duration(days: j.hstPengingat!))));
      }

      // Pastikan jadwal yang sudah selesai tetap tanggal aslinya
      final jadwalSelesai = perawatanProvider.jadwalList.firstWhere((j) => j.id == jadwalPertama.id);
      expect(jadwalSelesai.tanggalPelaksanaan, equals(tglTanamAwal.add(Duration(days: jadwalPertama.hstPengingat!))));
    });
  });

  group('Modul 1: Pengingat Rencana Tanam (FR-06)', () {
    setUp(() {
      NotificationService.resetStateForTesting();
    });

    test('Model SiklusTanam menghitung status hari ini & mendatang dengan benar', () {
      final now = DateTime.now();
      final hariIni = DateTime(now.year, now.month, now.day, 15, 30);
      final tigaHariLagi = DateTime(now.year, now.month, now.day).add(const Duration(days: 3));

      final siklusHariIni = SiklusTanam(
        idSiklus: 301,
        idLahan: 1,
        namaLahan: 'Lahan A',
        komoditas: 'Padi',
        tanggalRencanaTanam: hariIni,
      );
      expect(siklusHariIni.isJadwalTanamHariIni, isTrue);
      expect(siklusHariIni.isRencanaTanamMendatang, isFalse);
      expect(siklusHariIni.hariMenujuTanam, equals(0));

      final siklusMendatang = SiklusTanam(
        idSiklus: 302,
        idLahan: 1,
        namaLahan: 'Lahan B',
        komoditas: 'Tomat',
        tanggalRencanaTanam: tigaHariLagi,
      );
      expect(siklusMendatang.isJadwalTanamHariIni, isFalse);
      expect(siklusMendatang.isRencanaTanamMendatang, isTrue);
      expect(siklusMendatang.hariMenujuTanam, equals(3));
    });

    test('FR-06: Menambah siklus dengan tanggal rencana mendatang menjadwalkan pengingat Hari-H & H-1', () async {
      final siklusRepo = MockSiklusRepository();
      final siklusProvider = SiklusProvider(repository: siklusRepo);
      await Future.delayed(const Duration(milliseconds: 250));

      final now = DateTime.now();
      final limaHariLagi = DateTime(now.year, now.month, now.day).add(const Duration(days: 5));

      final siklusBaru = SiklusTanam(
        idSiklus: 401,
        idLahan: 1,
        namaLahan: 'Lahan Cabai',
        komoditas: 'Cabai Merah',
        tanggalRencanaTanam: limaHariLagi,
        statusSiklus: 'Berjalan',
      );

      final success = await siklusProvider.tambahSiklus(siklus: siklusBaru);
      expect(success, isTrue);

      final info = NotificationService.getInfoPengingat(401);
      expect(info, isNotNull);
      expect(info!.komoditas, equals('Cabai Merah'));
      expect(info.jadwalNotifikasiHariH, equals(DateTime(limaHariLagi.year, limaHariLagi.month, limaHariLagi.day, 7, 0)));
      final hMin1 = limaHariLagi.subtract(const Duration(days: 1));
      expect(info.jadwalNotifikasiHMin1, equals(DateTime(hMin1.year, hMin1.month, hMin1.day, 19, 0)));
    });

    test('FR-06: Mengubah tanggal tanam menjadwal ulang pengingat & menyelesaikan siklus membatalkannya', () async {
      final siklusRepo = MockSiklusRepository();
      final siklusProvider = SiklusProvider(repository: siklusRepo);
      await Future.delayed(const Duration(milliseconds: 250));

      final now = DateTime.now();
      final duaHariLagi = DateTime(now.year, now.month, now.day).add(const Duration(days: 2));
      final empatHariLagi = DateTime(now.year, now.month, now.day).add(const Duration(days: 4));

      await siklusProvider.tambahSiklus(
        siklus: SiklusTanam(
          idSiklus: 402,
          idLahan: 2,
          namaLahan: 'Lahan Bawang',
          komoditas: 'Bawang Merah',
          tanggalRencanaTanam: duaHariLagi,
          statusSiklus: 'Berjalan',
        ),
      );
      expect(NotificationService.getInfoPengingat(402), isNotNull);

      // Ubah tanggal rencana tanam ke 4 hari lagi
      await siklusProvider.updateTanggalTanam(
        idSiklus: 402,
        idLahan: 2,
        tanggalBaru: empatHariLagi,
      );

      final updatedInfo = NotificationService.getInfoPengingat(402);
      expect(updatedInfo, isNotNull);
      expect(updatedInfo!.jadwalNotifikasiHariH, equals(DateTime(empatHariLagi.year, empatHariLagi.month, empatHariLagi.day, 7, 0)));

      // Selesaikan siklus -> pengingat dibatalkan
      await siklusProvider.selesaikanSiklus(402);
      expect(NotificationService.getInfoPengingat(402), isNull);
    });

    testWidgets('FR-06 UI: PusatNotifikasiScreen menampilkan pengingat tanam hari ini dan mendatang', (tester) async {
      late SiklusProvider siklusProvider;
      final perawatanProvider = PerawatanProvider();

      await tester.runAsync(() async {
        final siklusRepo = MockSiklusRepository();
        siklusProvider = SiklusProvider(repository: siklusRepo);
        await Future.delayed(const Duration(milliseconds: 300));

        final now = DateTime.now();
        final today = DateTime(now.year, now.month, now.day);

        await siklusProvider.tambahSiklus(
          siklus: SiklusTanam(
            idSiklus: 501,
            idLahan: 1,
            namaLahan: 'Lahan Utama',
            komoditas: 'Tomat',
            tanggalRencanaTanam: today,
            statusSiklus: 'Berjalan',
          ),
        );

        await siklusProvider.tambahSiklus(
          siklus: SiklusTanam(
            idSiklus: 502,
            idLahan: 2,
            namaLahan: 'Lahan Belakang',
            komoditas: 'Kedelai',
            tanggalRencanaTanam: today.add(const Duration(days: 3)),
            statusSiklus: 'Berjalan',
          ),
        );
      });

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: siklusProvider),
            ChangeNotifierProvider.value(value: perawatanProvider),
          ],
          child: const MaterialApp(
            home: PusatNotifikasiScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Pusat Notifikasi'), findsOneWidget);
      expect(find.text('Pengingat Tanam Hari Ini'), findsOneWidget);
      expect(find.text('Rencana Tanam Tomat'), findsOneWidget);
      expect(find.text('Hari Ini!'), findsOneWidget);
      expect(find.text('Rencana Tanam Kedelai'), findsOneWidget);
      expect(find.text('H-3 Tanam'), findsOneWidget);
    });
  });
}
