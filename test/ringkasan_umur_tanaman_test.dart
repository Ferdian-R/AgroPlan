import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:agroplan/domain/models/siklus_tanam.dart';
import 'package:agroplan/ui/lahan/widgets/ringkasan_umur_tanaman.dart';

void main() {
  testWidgets('menampilkan umur dan membuka aksi untuk siklus yang tepat', (tester) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final siklus = SiklusTanam(idSiklus: 8, idLahan: 3, namaLahan: 'Andalas',
        komoditas: 'Jagung', tanggalRencanaTanam: today.subtract(const Duration(days: 10)));
    var jadwal = false;
    var laporan = false;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SizedBox(
      height: 210, width: 270,
      child: RingkasanUmurTanaman(siklus: siklus, onJadwal: () => jadwal = true, onLapor: () => laporan = true),
    ))));
    expect(find.text('10 HST'), findsOneWidget);
    expect(find.text('Andalas'), findsOneWidget);
    await tester.tap(find.text('Jadwal'));
    await tester.tap(find.text('Lapor'));
    expect(jadwal, isTrue);
    expect(laporan, isTrue);
  });

  testWidgets('rencana mendatang tidak ditampilkan sebagai umur tanaman', (tester) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final siklus = SiklusTanam(idSiklus: 9, idLahan: 3, namaLahan: 'Andalas',
        komoditas: 'Padi', tanggalRencanaTanam: today.add(const Duration(days: 3)));
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SizedBox(
      height: 210, width: 270,
      child: RingkasanUmurTanaman(siklus: siklus, onJadwal: () {}, onLapor: () {}),
    ))));
    expect(find.text('Rencana tanam 3 hari lagi'), findsOneWidget);
    expect(find.text('0 HST'), findsNothing);
  });
}
