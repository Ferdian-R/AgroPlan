import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:agroplan/data/services/offline_manager.dart';
import 'package:agroplan/ui/lahan/view_models/lahan_provider.dart';
import 'package:agroplan/ui/lahan/view_models/siklus_provider.dart';

class StubOfflineManager extends OfflineManager {
  StubOfflineManager(this.data);
  final List<Map<String, Object?>> data;
  @override
  List<Map<String, Object?>> get rows => data;
}

void main() {
  test('lahan dan siklus tersinkron menggunakan ID server sebelum daftar dimuat ulang', () {
    final offline = StubOfflineManager([
      {'kind': 'lahan_baru', 'state': 'synced', 'local_id': 4, 'server_id': 15,
        'payload': jsonEncode({'nama_lahan': 'Lahan', 'lokasi': 'Padang', 'luas_lahan': 1.0, 'komoditas_utama': 'Padi'}), 'photo_path': null},
      {'kind': 'siklus_baru', 'state': 'synced', 'local_id': 5, 'server_id': 16,
        'payload': jsonEncode({'id_lahan': 15, 'nama_lahan': 'Lahan', 'komoditas': 'Jagung', 'tanggal_rencana_tanam': '2026-12-13'})},
    ]);
    final lahan = LahanProvider(offline: offline, autoLoad: false);
    final siklus = SiklusProvider(offline: offline, autoLoad: false);
    expect(lahan.lahanList.single.idLahan, 15);
    expect(siklus.siklusList.single.idSiklus, 16);
    expect(siklus.getDaftarSiklusAktif(15).single.idSiklus, 16);
    lahan.dispose();
    siklus.dispose();
    offline.dispose();
  });

  test('data yang belum tersinkron tetap menggunakan ID sementara', () {
    final offline = StubOfflineManager([
      {'kind': 'lahan_baru', 'state': 'pending', 'local_id': 4, 'server_id': null,
        'payload': jsonEncode({'nama_lahan': 'Lahan', 'lokasi': 'Padang', 'luas_lahan': 1.0, 'komoditas_utama': 'Padi'}), 'photo_path': null},
    ]);
    final provider = LahanProvider(offline: offline, autoLoad: false);
    expect(provider.lahanList.single.idLahan, -4);
    provider.dispose();
    offline.dispose();
  });

  test('hapus lahan yang belum terkirim memberi penjelasan dan tidak mengirim penghapusan', () async {
    final provider = LahanProvider(autoLoad: false);
    expect(await provider.hapusLahan(-4), isFalse);
    expect(provider.errorMessage, contains('belum terkirim'));
    provider.dispose();
  });
}
