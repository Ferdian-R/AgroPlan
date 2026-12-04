/// Model data produktivitas satu komoditas.
class ReferensiKomoditas {
  final String nama;
  final double produktivitas; // ton/ha
  final String wilayahAcuan;
  final String statusVerifikasi;

  const ReferensiKomoditas({
    required this.nama,
    required this.produktivitas,
    required this.wilayahAcuan,
    this.statusVerifikasi = 'Referensi awal, perlu diverifikasi',
  });
}

/// Model satu baris template kegiatan perawatan per komoditas.
class TemplateJadwal {
  final String komoditas;
  final String namaKegiatan;
  final String waktuSumber; // Deskripsi rentang dari sumber
  final int hstPengingat; // Hari Setelah Tanam untuk pengingat
  final String sumber; // Kode sumber (S1, S2, dst.)

  const TemplateJadwal({
    required this.komoditas,
    required this.namaKegiatan,
    required this.waktuSumber,
    required this.hstPengingat,
    required this.sumber,
  });
}
