import 'package:agroplan/data/services/api_service.dart';

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:agroplan/config/api_config.dart';
import 'package:agroplan/domain/models/jadwal_perawatan.dart';
import 'package:agroplan/domain/models/lahan.dart';
import 'package:agroplan/data/referensi_komoditas.dart';

/// Akses jaringan jadwal. Operasi latar belakang mempertahankan perilaku lama.
class PerawatanRepository extends ChangeNotifier {
  PerawatanRepository({ApiService? service})
    : _service = service ?? const ApiService();
  final ApiService _service;

  final List<JadwalPerawatan> _jadwalList = [];
  int _idCounter = 0;

  List<JadwalPerawatan> get jadwalList => List.unmodifiable(_jadwalList);

  void terapkanHasil(List<JadwalPerawatan>? data) {
    if (data != null) {
      _jadwalList.clear();
      _jadwalList.addAll(data);
      _jadwalList.sort((a, b) => a.tanggalEfektif.compareTo(b.tanggalEfektif));
    }
  }

  void generateJadwalOtomatis({
    required Lahan lahan,
    required String komoditas,
    required DateTime tanggalTanam,
  }) {
    final templates = DataReferensi.templateUntukKomoditas(komoditas);

    for (final template in templates) {
      _idCounter++;
      final jadwal = JadwalPerawatan.dariTemplate(
        id: _idCounter,
        idLahan: lahan.idLahan,
        namaLahan: lahan.namaLahan,
        komoditas: komoditas,
        tanggalTanam: tanggalTanam,
        namaKegiatan: template.namaKegiatan,
        hstPengingat: template.hstPengingat,
        waktuSumber: template.waktuSumber,
      );
      _jadwalList.add(jadwal);
    }

    // Urutkan jadwal berdasarkan tanggal
    _jadwalList.sort(
      (a, b) => a.tanggalPelaksanaan.compareTo(b.tanggalPelaksanaan),
    );
    notifyListeners();
  }

  // ─────────── FR-13: Penyesuaian Jadwal Saat Tanggal Tanam Berubah ───────────

  /// Menyesuaikan tanggal jadwal perawatan saat tanggal tanam berubah (FR-13).
  ///
  /// Sesuai PRD FR-13: "Jika tanggal tanam berubah, jadwal yang belum selesai disesuaikan."
  /// - Jadwal yang statusnya [StatusPelaksanaan.belum] atau [StatusPelaksanaan.ditunda]
  ///   akan dihitung ulang tanggal pelaksanaannya:
  ///   `tanggalPelaksanaan = tanggalTanamBaru + Duration(days: hstPengingat)`
  /// - Tanggal ditunda (jika ada) di-reset agar sinkron kembali dengan acuan tanggal tanam baru.
  /// - Jadwal yang sudah [StatusPelaksanaan.selesai] TIDAK diubah
  ///   untuk menjaga keaslian riwayat kegiatan perawatan yang telah dilaksanakan.
  void sesuaikanTanggalTanam({
    required int idLahan,
    required DateTime tanggalTanamBaru,
    String? komoditas,
  }) {
    for (int i = 0; i < _jadwalList.length; i++) {
      final j = _jadwalList[i];
      // Hanya sesuaikan jadwal untuk lahan ini yang belum selesai dan memiliki hstPengingat
      // Jika parameter komoditas diberikan, sesuaikan hanya jadwal yang relevan dengan komoditas tersebut
      final cocokKomoditas =
          komoditas == null || j.komoditas == null || j.komoditas == komoditas;
      if (j.idLahan == idLahan &&
          cocokKomoditas &&
          j.status != StatusPelaksanaan.selesai &&
          j.hstPengingat != null) {
        final tanggalPelaksanaanBaru = tanggalTanamBaru.add(
          Duration(days: j.hstPengingat!),
        );
        _jadwalList[i] = j.copyWith(
          tanggalPelaksanaan: tanggalPelaksanaanBaru,
          tanggalDitunda: null,
          status: StatusPelaksanaan.belum,
        );
      }
    }

    _jadwalList.sort((a, b) => a.tanggalEfektif.compareTo(b.tanggalEfektif));
    notifyListeners();
  }

  // ─────────── CRUD Manual ───────────

  /// Tambah jadwal perawatan manual dan sinkronisasi ke REST API
  void tambahJadwal(JadwalPerawatan jadwal) {
    _idCounter++;
    final withId = jadwal.copyWith(id: _idCounter);
    _jadwalList.add(withId);
    _jadwalList.sort(
      (a, b) => a.tanggalPelaksanaan.compareTo(b.tanggalPelaksanaan),
    );
    notifyListeners();

    // Sinkronisasi ke REST API di background
    tambah(withId);
  }

  /// Update jadwal (edit data)
  void updateJadwal(JadwalPerawatan jadwalBaru) {
    final index = _jadwalList.indexWhere((j) => j.id == jadwalBaru.id);
    if (index != -1) {
      _jadwalList[index] = jadwalBaru;
      _jadwalList.sort(
        (a, b) => a.tanggalPelaksanaan.compareTo(b.tanggalPelaksanaan),
      );
      notifyListeners();
    }
  }

  /// Hapus jadwal berdasarkan ID dan sinkronisasi ke API
  void hapusJadwal(int id) {
    _jadwalList.removeWhere((j) => j.id == id);
    notifyListeners();

    hapus(id);
  }

  // ─────────── FR-15: Update Status Pelaksanaan ───────────

  /// Ubah status menjadi Selesai dan sinkronisasi ke API
  void tandaiSelesai(int id) {
    final index = _jadwalList.indexWhere((j) => j.id == id);
    if (index != -1) {
      _jadwalList[index] = _jadwalList[index].copyWith(
        status: StatusPelaksanaan.selesai,
      );
      notifyListeners();

      ubahStatus(id, 'Selesai');
    }
  }

  /// Ubah status menjadi Ditunda dengan tanggal baru dan sinkronisasi ke API
  void tandaiDitunda(int id, DateTime tanggalBaru) {
    final index = _jadwalList.indexWhere((j) => j.id == id);
    if (index != -1) {
      _jadwalList[index] = _jadwalList[index].copyWith(
        status: StatusPelaksanaan.ditunda,
        tanggalDitunda: tanggalBaru,
      );
      _jadwalList.sort((a, b) => a.tanggalEfektif.compareTo(b.tanggalEfektif));
      notifyListeners();

      ubahStatus(id, 'Ditunda', tanggalBaru: tanggalBaru);
    }
  }

  /// Kembalikan status ke Belum (reset)
  void tandaiBelum(int id) {
    final index = _jadwalList.indexWhere((j) => j.id == id);
    if (index != -1) {
      // Buat ulang tanpa tanggalDitunda
      _jadwalList[index] = JadwalPerawatan(
        id: _jadwalList[index].id,
        namaKegiatan: _jadwalList[index].namaKegiatan,
        idLahan: _jadwalList[index].idLahan,
        namaLahan: _jadwalList[index].namaLahan,
        jenisPerawatan: _jadwalList[index].jenisPerawatan,
        tanggalPelaksanaan: _jadwalList[index].tanggalPelaksanaan,
        catatan: _jadwalList[index].catatan,
        tanggalDibuat: _jadwalList[index].tanggalDibuat,
        status: StatusPelaksanaan.belum,
        waktuSumber: _jadwalList[index].waktuSumber,
        hstPengingat: _jadwalList[index].hstPengingat,
        komoditas: _jadwalList[index].komoditas,
        isOtomatis: _jadwalList[index].isOtomatis,
      );
      notifyListeners();
    }
  }

  Future<List<JadwalPerawatan>?> load({int? idLahan, int? idSiklus}) async {
    String url = ApiConfig.jadwal;
    if (idLahan != null || idSiklus != null) {
      final query = <String>[];
      if (idLahan != null) query.add('id_lahan=$idLahan');
      if (idSiklus != null) query.add('id_siklus=$idSiklus');
      url += '?${query.join('&')}';
    }
    final response = await _service
        .get(Uri.parse(url))
        .timeout(const Duration(seconds: 4));
    if (response.statusCode != 200) throw Exception('Gagal memuat jadwal.');
    final data = json.decode(response.body)['data'] as List<dynamic>? ?? [];
    return data
        .map((item) => JadwalPerawatan.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<void> simpanKeServer(JadwalPerawatan jadwal, {int? idSiklus, bool edit = false}) async {
    final body = {...jadwal.toJson()};
    if (idSiklus != null) body['id_siklus'] = idSiklus;
    final response = edit
        ? await _service.put(Uri.parse('${ApiConfig.jadwal}/${jadwal.id}'), headers: {'Content-Type': 'application/json'}, body: json.encode(body))
        : await _service.post(Uri.parse(ApiConfig.jadwal), headers: {'Content-Type': 'application/json'}, body: json.encode(body));
    if (response.statusCode != 200 && response.statusCode != 201) throw Exception('Gagal menyimpan jadwal.');
  }

  Future<void> hapusDariServer(int id) async {
    final response = await _service.delete(Uri.parse('${ApiConfig.jadwal}/$id'));
    if (response.statusCode != 200) throw Exception('Gagal menghapus jadwal.');
  }

  Future<void> ubahStatusDiServer(int id, String status, {DateTime? tanggal}) async {
    final response = await _service.put(Uri.parse('${ApiConfig.jadwal}/$id/status'),
      headers: {'Content-Type': 'application/json'}, body: json.encode({
        'status_pelaksanaan': status,
        if (tanggal != null) 'tanggal_ditunda': tanggal.toIso8601String().split('T')[0],
      }));
    if (response.statusCode != 200) throw Exception('Gagal memperbarui status jadwal.');
  }

  void tambah(JadwalPerawatan jadwal) {
    _service
        .post(
          Uri.parse(ApiConfig.jadwal),
          headers: {'Content-Type': 'application/json'},
          body: json.encode({
            'id_lahan': jadwal.idLahan,
            'id_siklus': 1,
            'nama_kegiatan': jadwal.namaKegiatan,
            'jenis_perawatan': jadwal.jenisPerawatan,
            'tanggal_pelaksanaan': jadwal.tanggalPelaksanaan
                .toIso8601String()
                .split('T')[0],
            'catatan': jadwal.catatan ?? '',
          }),
        )
        .timeout(const Duration(seconds: 4))
        .catchError((e) {
          debugPrint('⚠️ Gagal sync tambah jadwal ke API: $e');
          return http.Response('', 500);
        });
  }

  void hapus(int id) {
    _service
        .delete(Uri.parse('${ApiConfig.jadwal}/$id'))
        .timeout(const Duration(seconds: 4))
        .catchError((e) {
          debugPrint('⚠️ Gagal sync hapus jadwal ke API: $e');
          return http.Response('', 500);
        });
  }

  void ubahStatus(int id, String status, {DateTime? tanggalBaru}) {
    _service
        .put(
          Uri.parse('${ApiConfig.jadwal}/$id/status'),
          headers: {'Content-Type': 'application/json'},
          body: json.encode({
            'status_pelaksanaan': status,
            if (tanggalBaru != null)
              'tanggal_ditunda': tanggalBaru.toIso8601String().split('T')[0],
          }),
        )
        .timeout(const Duration(seconds: 4))
        .catchError((e) {
          debugPrint('⚠️ Gagal sync status ${status.toLowerCase()} ke API: $e');
          return http.Response('', 500);
        });
  }
}
