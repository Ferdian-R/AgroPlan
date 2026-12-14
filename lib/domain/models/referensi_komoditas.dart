class ReferensiKomoditas {
  final String nama;
  final double produktivitas;
  final String wilayahAcuan;
  final String statusVerifikasi;

  const ReferensiKomoditas({
    required this.nama,
    required this.produktivitas,
    required this.wilayahAcuan,
    this.statusVerifikasi = 'Referensi awal, perlu diverifikasi',
  });
}

class TemplateJadwal {
  final String komoditas;
  final String namaKegiatan;
  final String waktuSumber;
  final int hstPengingat;
  final String sumber;

  const TemplateJadwal({
    required this.komoditas,
    required this.namaKegiatan,
    required this.waktuSumber,
    required this.hstPengingat,
    required this.sumber,
  });
}
