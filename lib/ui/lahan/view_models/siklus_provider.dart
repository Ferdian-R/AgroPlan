import 'package:flutter/material.dart';
import 'package:agroplan/data/repositories/siklus_repository.dart';
import 'package:agroplan/domain/models/lahan.dart';
import 'package:agroplan/domain/models/siklus_tanam.dart';
import 'package:agroplan/data/services/notification_service.dart';

/// Provider pengelola state Siklus Tanam (Modul 1: FR-05 & FR-06).
/// Terintegrasi dengan PerawatanProvider untuk jadwal otomatis
/// dan NotificationService untuk pengingat tanggal rencana tanam.
class SiklusProvider extends ChangeNotifier {
  PengingatTanamInfo? infoPengingat(int idSiklus) =>
      NotificationService.getInfoPengingat(idSiklus);

  Future<void> kirimPengingatTanam(SiklusTanam siklus) =>
      NotificationService.kirimNotifikasiRencanaTanam(
        idSiklus: siklus.idSiklus,
        komoditas: siklus.komoditas,
        namaLahan: siklus.namaLahan,
        tanggalFormatted: siklus.formattedTanggalTanam,
      );

  Future<void> kirimPengingatTanamAtauContoh(List<SiklusTanam> aktif) async {
    if (aktif.isNotEmpty) {
      await kirimPengingatTanam(aktif.first);
    } else {
      await NotificationService.showNotification(
        id: 101,
        title: '🌱 Pengingat Tanam AgroPlan',
        body: 'Pengingat rencana tanam siap aktif ketika Anda menjadwalkan siklus tanam baru!',
        payload: '/daftar-siklus',
        isTanamChannel: true,
      );
    }
  }

  final SiklusRepository _repository;

  List<SiklusTanam> _siklusList = [];
  bool _isLoading = false;
  String? _errorMessage;

  SiklusProvider({SiklusRepository? repository})
    : _repository = repository ?? MockSiklusRepository() {
    loadDaftarSiklus();
  }

  List<SiklusTanam> get siklusList => _siklusList;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  /// Memuat seluruh daftar siklus tanam dari repository
  Future<void> loadDaftarSiklus() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _siklusList = await _repository.getDaftarSiklus();
      await NotificationService.sinkronkanPengingatSiklus(_siklusList);
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _isLoading = false;
      _errorMessage = 'Gagal memuat data siklus: $e';
      notifyListeners();
    }
  }

  /// Mendapatkan seluruh siklus aktif (status: 'Berjalan') pada suatu lahan
  List<SiklusTanam> getDaftarSiklusAktif(int idLahan) {
    return _siklusList
        .where((s) => s.idLahan == idLahan && s.isBerjalan)
        .toList();
  }

  /// Mendapatkan siklus aktif pertama (status: 'Berjalan') pada suatu lahan (jika ada)
  SiklusTanam? getSiklusAktif(int idLahan) {
    try {
      return _siklusList.firstWhere(
        (s) => s.idLahan == idLahan && s.isBerjalan,
      );
    } catch (_) {
      return null;
    }
  }

  /// Mendapatkan seluruh riwayat siklus tanam pada suatu lahan
  List<SiklusTanam> getSiklusByLahan(int idLahan) {
    return _siklusList.where((s) => s.idLahan == idLahan).toList();
  }

  /// Mendapatkan siklus tanam berdasarkan id siklus
  SiklusTanam? getSiklusById(int idSiklus) {
    try {
      return _siklusList.firstWhere((s) => s.idSiklus == idSiklus);
    } catch (_) {
      return null;
    }
  }

  /// Menambahkan siklus tanam baru untuk suatu lahan (FR-05).
  /// Satu lahan dapat menampung beberapa siklus tanam aktif (multi-komoditas / tumpang sari).
  ///
  /// Secara otomatis memicu pembuatan jadwal perawatan pada Modul 3
  /// melalui operasi jadwal yang diberikan pemanggil.
  Future<bool> tambahSiklus({
    required SiklusTanam siklus,
    Lahan? lahan,
    Future<bool> Function(Lahan)? updateLahan,
    void Function({
      required Lahan lahan,
      required String komoditas,
      required DateTime tanggalTanam,
    })?
    buatJadwal,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final success = await _repository.tambahSiklus(siklus);
      if (success) {
        await loadDaftarSiklus();

        // Update komoditas acuan lahan jika ada
        if (lahan != null && updateLahan != null) {
          try {
            String komoditasBaru = siklus.komoditas;
            if (lahan.komoditasUtama.isNotEmpty &&
                lahan.komoditasUtama != 'Belum Ditanami') {
              final list = lahan.komoditasUtama
                  .split(',')
                  .map((e) => e.trim())
                  .where((e) => e.isNotEmpty)
                  .toList();
              if (!list.contains(siklus.komoditas)) {
                list.add(siklus.komoditas);
                komoditasBaru = list.join(', ');
              } else {
                komoditasBaru = lahan.komoditasUtama;
              }
            }
            updateLahan(lahan.copyWith(komoditasUtama: komoditasBaru));
          } catch (_) {}
        }

        // Integrasi Modul 1 → Modul 3: Generate jadwal perawatan otomatis
        if (buatJadwal != null && lahan != null) {
          buatJadwal(
            lahan: lahan,
            komoditas: siklus.komoditas,
            tanggalTanam: siklus.tanggalRencanaTanam,
          );
        }

        // FR-06: Pastikan pengingat rencana tanam aktif untuk siklus yang baru disimpan
        final sudahTersinkron = _siklusList.any(
          (s) =>
              s.idSiklus == siklus.idSiklus ||
              (s.idLahan == siklus.idLahan &&
                  s.komoditas == siklus.komoditas &&
                  s.tanggalTanamDateOnly == siklus.tanggalTanamDateOnly),
        );
        if (!sudahTersinkron) {
          await NotificationService.jadwalkanPengingatTanam(siklus: siklus);
        }
      }
      return success;
    } catch (e) {
      _isLoading = false;
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  /// Menandai siklus tanam sebagai 'Selesai' (FR-18)
  Future<bool> selesaikanSiklus(int idSiklus) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final success = await _repository.updateStatusSiklus(idSiklus, 'Selesai');
      if (success) {
        // FR-06: Batalkan pengingat tanam karena siklus sudah diselesaikan
        await NotificationService.batalkanPengingatTanam(idSiklus);
        await loadDaftarSiklus();
      }
      return success;
    } catch (e) {
      _isLoading = false;
      _errorMessage = 'Gagal menyelesaikan siklus: $e';
      notifyListeners();
      return false;
    }
  }

  /// Memperbarui tanggal tanam pada siklus aktif dan menyesuaikan jadwal perawatan belum selesai (FR-13).
  Future<bool> updateTanggalTanam({
    required int idSiklus,
    required int idLahan,
    required DateTime tanggalBaru,
    void Function({
      required int idLahan,
      required DateTime tanggalTanamBaru,
      String? komoditas,
    })?
    sesuaikanJadwal,
    String? komoditas,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final success = await _repository.updateTanggalTanam(
        idSiklus,
        tanggalBaru,
      );
      if (success) {
        // FR-06: Reset pengingat lama lalu jadwalkan ulang untuk tanggal tanam baru
        await NotificationService.batalkanPengingatTanam(idSiklus);
        await loadDaftarSiklus();

        final updatedSiklus = getSiklusById(idSiklus);
        if (updatedSiklus != null) {
          await NotificationService.jadwalkanPengingatTanam(
            siklus: updatedSiklus,
          );
        }

        // FR-13: Jika tanggal tanam berubah, jadwal yang belum selesai disesuaikan
        if (sesuaikanJadwal != null) {
          sesuaikanJadwal(
            idLahan: idLahan,
            tanggalTanamBaru: tanggalBaru,
            komoditas: komoditas,
          );
        }
      }
      return success;
    } catch (e) {
      _isLoading = false;
      _errorMessage = 'Gagal memperbarui tanggal tanam: $e';
      notifyListeners();
      return false;
    }
  }

  /// Membatalkan seluruh pengingat rencana tanam untuk siklus pada lahan yang dihapus.
  Future<void> batalkanPengingatUntukLahan(int idLahan) async {
    final siklusLahan = getSiklusByLahan(idLahan);
    for (final s in siklusLahan) {
      await NotificationService.batalkanPengingatTanam(s.idSiklus);
    }
  }
}
