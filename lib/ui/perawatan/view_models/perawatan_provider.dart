import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:agroplan/data/referensi_komoditas.dart';
import 'package:agroplan/data/repositories/perawatan_repository.dart';
import 'package:agroplan/domain/models/jadwal_perawatan.dart';
import 'package:agroplan/domain/models/lahan.dart';
import 'package:agroplan/domain/models/siklus_tanam.dart';
import 'package:agroplan/data/services/fcm_service.dart';
import 'package:agroplan/domain/models/push_notification_message.dart';
import 'package:agroplan/data/services/offline_manager.dart';
import 'package:agroplan/data/services/api_cache_service.dart';
import 'dart:convert';

/// Provider pengelola state Jadwal Perawatan & Estimasi Panen (Modul 3).
///
/// Mengelola:
/// - Jadwal perawatan otomatis dari template komoditas (FR-13)
/// - Jadwal perawatan manual yang ditambah pengguna
/// - Status pelaksanaan: Belum / Selesai / Ditunda (FR-15)
/// - Estimasi panen otomatis: Luas (ha) × Produktivitas (ton/ha) (FR-16)
class PerawatanProvider extends ChangeNotifier {
  PerawatanProvider({
    PerawatanRepository? repository,
    bool ownsRepository = false,
    this.offline,
    this.cacheService,
  }) : _repository = repository ?? PerawatanRepository(),
       _ownsRepository = repository == null || ownsRepository {
    _repository.addListener(notifyListeners);
    offline?.addListener(notifyListeners);
  }
  final bool _ownsRepository;
  final OfflineManager? offline;
  final CachedApiService? cacheService;

  @override
  void dispose() {
    _repository.removeListener(notifyListeners);
    offline?.removeListener(notifyListeners);
    if (_ownsRepository) _repository.dispose();
    super.dispose();
  }

  final PerawatanRepository _repository;
  // ─────────────── STATE ───────────────
  List<JadwalPerawatan> get _jadwalList {
    final items = _repository.jadwalList.toList();
    for (final row in offline?.rows ?? <Map<String, Object?>>[]) {
      if (row['kind'] != 'jadwal' || row['state'] == 'archived' || row['state'] == 'removed') continue;
      try {
        final data = jsonDecode(row['payload'] as String) as Map;
        final index = items.indexWhere((j) => j.id == data['id_jadwal']);
        if (index < 0) continue;
        final change = data['perubahan'] as Map;
        final status = switch (change['status_pelaksanaan']) {
          'Selesai' => StatusPelaksanaan.selesai,
          'Ditunda' => StatusPelaksanaan.ditunda,
          _ => StatusPelaksanaan.belum,
        };
        items[index] = items[index].copyWith(status: status,
          tanggalDitunda: change['tanggal_ditunda'] == null ? null : DateTime.parse(change['tanggal_ditunda'] as String));
      } catch (_) { /* Antrean rusak tetap tersimpan untuk pemeriksaan. */ }
    }
    return items;
  }
  bool _isLoading = false;
  bool _lastSavedOffline = false;
  String? _errorMessage;
  int _generation = 0;

  List<JadwalPerawatan> get jadwalList => List.unmodifiable(_jadwalList);
  bool get isLoading => _isLoading;
  bool get lastSavedOffline => _lastSavedOffline;
  String? get errorMessage => _errorMessage;

  String? statusLokal(int id) {
    String? status;
    for (final row in offline?.rows ?? <Map<String, Object?>>[]) {
      if (row['kind'] != 'jadwal' || row['state'] == 'archived' || row['state'] == 'removed') continue;
      try {
        final payload = jsonDecode(row['payload'] as String) as Map;
        if (payload['id_jadwal'] == id) status = row['state'] as String?;
      } catch (_) {}
    }
    return status;
  }

  void clearData() {
    _generation++;
    _repository.clearData();
    _isLoading = false;
    _errorMessage = null;
    notifyListeners();
  }

  Future<void> simpanJadwalServer(JadwalPerawatan jadwal, {int? idSiklus, bool edit = false}) async {
    await _repository.simpanKeServer(jadwal, idSiklus: idSiklus, edit: edit);
    await loadJadwalDariApi();
  }

  Future<void> hapusJadwalServer(int id) async {
    await _repository.hapusDariServer(id);
    await loadJadwalDariApi();
  }

  Future<void> ubahStatusServer(int id, String status, {DateTime? tanggal}) async {
    _lastSavedOffline = false;
    if (offline != null) {
      final old = _jadwalList.firstWhere((j) => j.id == id);
      if (status == 'Ditunda' && tanggal == null) throw ArgumentError('Pilih tanggal tunda.');
      String date(DateTime value) => value.toIso8601String().split('T')[0];
      final syncedNow = await offline!.addStatus({
        'id_jadwal': id,
        'sebelum': {'status_pelaksanaan': old.status.label,
          'tanggal_pelaksanaan': date(old.tanggalPelaksanaan),
          'tanggal_ditunda': old.tanggalDitunda == null ? null : date(old.tanggalDitunda!)},
        'perubahan': {'status_pelaksanaan': status,
          'tanggal_ditunda': tanggal == null ? null : date(tanggal)},
      });
      _lastSavedOffline = !syncedNow;
      return;
    }
    await _repository.ubahStatusDiServer(id, status, tanggal: tanggal);
    await loadJadwalDariApi();
  }

  /// Memuat jadwal perawatan langsung dari REST API MySQL backend
  Future<void> loadJadwalDariApi({int? idLahan, int? idSiklus}) async {
    final generation = _generation;
    final syncedBeforeLoad = (offline?.rows ?? <Map<String, Object?>>[])
        .where((row) => row['kind'] == 'jadwal' && row['state'] == 'synced').toList();
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final data = await _repository.load(idLahan: idLahan, idSiklus: idSiklus);
      if (generation != _generation) return;
      _repository.terapkanHasil(data);
      if (offline != null && cacheService != null && !cacheService!.staleResources.value.contains('jadwal')) {
        final ids = <int>[];
        for (final row in syncedBeforeLoad) {
          try {
            final payload = jsonDecode(row['payload'] as String) as Map;
            final change = payload['perubahan'] as Map;
            final matches = (data ?? []).where((j) => j.id == payload['id_jadwal'] &&
              j.status.label == change['status_pelaksanaan'] &&
              (j.tanggalDitunda?.toIso8601String().split('T')[0]) == change['tanggal_ditunda']);
            if (matches.isNotEmpty) ids.add(row['local_id'] as int);
          } catch (_) {}
        }
        await offline!.clearSynced(ids);
      }
    } catch (e) {
      if (generation != _generation) return;
      debugPrint('⚠️ PerawatanProvider.loadJadwalDariApi fallback: $e');
      _errorMessage = 'Gagal memuat jadwal. Periksa koneksi atau sesi Anda.';
    } finally {
      if (generation == _generation) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  // ─────────── FR-13: Generate Jadwal Otomatis dari Template ───────────

  /// Buat jadwal perawatan otomatis berdasarkan komoditas dan tanggal tanam.
  /// Dipanggil saat siklus tanam baru dibuat (Modul 1 → Modul 3).
  void generateJadwalOtomatis({
    required Lahan lahan,
    required String komoditas,
    required DateTime tanggalTanam,
  }) => _repository.generateJadwalOtomatis(
    lahan: lahan,
    komoditas: komoditas,
    tanggalTanam: tanggalTanam,
  );

  void sesuaikanTanggalTanam({
    required int idLahan,
    required DateTime tanggalTanamBaru,
    String? komoditas,
    int? idSiklus,
  }) => _repository.sesuaikanTanggalTanam(
    idLahan: idLahan,
    tanggalTanamBaru: tanggalTanamBaru,
    komoditas: komoditas,
    idSiklus: idSiklus,
  );

  void tambahJadwal(JadwalPerawatan jadwal) => _repository.tambahJadwal(jadwal);
  void updateJadwal(JadwalPerawatan jadwal) => _repository.updateJadwal(jadwal);
  void hapusJadwal(int id) => _repository.hapusJadwal(id);
  void tandaiSelesai(int id) => _repository.tandaiSelesai(id);
  void tandaiDitunda(int id, DateTime tanggalBaru) =>
      _repository.tandaiDitunda(id, tanggalBaru);
  void tandaiBelum(int id) => _repository.tandaiBelum(id);

  /// Mengisi jadwal lokal dengan aturan yang sebelumnya berada di layar.
  void siapkanJadwal(List<Lahan> lahanList, List<SiklusTanam> siklusList) {
    if (jadwalList.isNotEmpty) return;
    for (final lahan in lahanList) {
      final aktif = siklusList.where(
        (s) => s.idLahan == lahan.idLahan && s.isBerjalan,
      );
      if (aktif.isNotEmpty) {
        for (final siklus in aktif) {
          generateJadwalOtomatis(
            lahan: lahan,
            komoditas: siklus.komoditas,
            tanggalTanam: siklus.tanggalRencanaTanam,
          );
        }
      } else {
        final komoditas =
            lahan.komoditasUtama.isNotEmpty &&
                lahan.komoditasUtama != 'Belum Ditanami'
            ? lahan.komoditasUtama
            : 'Padi';
        generateJadwalOtomatis(
          lahan: lahan,
          komoditas: komoditas,
          tanggalTanam: lahan.tanggalDibuat ?? DateTime.now(),
        );
      }
    }
  }

  /// Mengirim push notification uji coba jadwal perawatan melalui backend FCM.
  Future<({bool success, String message})> kirimPengingatManual() async {
    final belum = jadwalDenganStatus(StatusPelaksanaan.belum);
    if (belum.isEmpty) {
      return FcmService.kirimNotifikasiUjiViaBackend(
        type: PushNotificationType.maintenance,
        title: 'AgroPlan: Perawatan Tanaman',
        body: 'Semua jadwal perawatan telah terlaksana dengan baik!',
      );
    }
    final target = belum.first;
    return FcmService.kirimNotifikasiUjiViaBackend(
      type: PushNotificationType.maintenance,
      idLahan: target.idLahan,
      idJadwal: target.id,
      title: 'Pengingat Perawatan: ${target.namaKegiatan}',
      body: 'Jadwal ${target.namaKegiatan} di ${target.namaLahan} jatuh tempo.',
    );
  }

  // ─────────── FR-14: Filter & Query ───────────

  /// Jadwal untuk lahan tertentu
  List<JadwalPerawatan> jadwalUntukLahan(int idLahan) {
    return _jadwalList.where((j) => j.idLahan == idLahan).toList();
  }

  /// Jadwal untuk siklus tanam tertentu (FR-14)
  List<JadwalPerawatan> jadwalUntukSiklus(int idSiklus) {
    return _jadwalList.where((j) => j.idSiklus == idSiklus).toList();
  }

  /// Jadwal dengan status tertentu
  List<JadwalPerawatan> jadwalDenganStatus(StatusPelaksanaan status) {
    return _jadwalList.where((j) => j.status == status).toList();
  }

  /// Jumlah jadwal per status (untuk ringkasan)
  int get jumlahBelum =>
      _jadwalList.where((j) => j.status == StatusPelaksanaan.belum).length;
  int get jumlahSelesai =>
      _jadwalList.where((j) => j.status == StatusPelaksanaan.selesai).length;
  int get jumlahDitunda =>
      _jadwalList.where((j) => j.status == StatusPelaksanaan.ditunda).length;

  /// Jadwal yang sudah jatuh tempo dan belum selesai (termasuk yang ditunda & tanggal barunya tiba)
  List<JadwalPerawatan> get jadwalJatuhTempo {
    return _jadwalList
        .where((j) => j.isJatuhTempo && j.status != StatusPelaksanaan.selesai)
        .toList();
  }

  // ─────────── FR-16: Estimasi Panen ───────────

  /// Hitung estimasi panen untuk komoditas dan luas lahan tertentu.
  /// Rumus PRD: Estimasi (ton) = Luas (ha) × Produktivitas (ton/ha)
  /// Mengembalikan null jika komoditas tidak ditemukan.
  static double? hitungEstimasi({
    required String komoditas,
    required double luasHa,
  }) {
    final ref = DataReferensi.cariKomoditas(komoditas);
    if (ref == null) return null;
    return luasHa * ref.produktivitas;
  }

  /// Ambil data referensi komoditas (untuk tampilan detail estimasi)
  static List<ReferensiKomoditas> get daftarKomoditas =>
      DataReferensi.daftarKomoditas;
  static List<TemplateJadwal> templateKomoditas(String komoditas) =>
      DataReferensi.templateJadwal
          .where((t) => t.komoditas.toLowerCase() == komoditas.toLowerCase())
          .toList();

  static ReferensiKomoditas? getReferensiKomoditas(String komoditas) {
    return DataReferensi.cariKomoditas(komoditas);
  }
}
