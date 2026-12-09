module.exports = {
  selectLaporanKondisi1: 'SELECT p.*,l.nama_lahan,s.komoditas FROM laporan_kondisi p JOIN siklus_tanam s ON s.id_siklus=p.id_siklus AND s.id_lahan=p.id_lahan JOIN lahan l ON l.id_lahan=s.id_lahan WHERE l.id_pengguna=?',
  andP1: ' AND p.id_lahan=?',
  andP2: ' AND p.id_siklus=?',
  orderBy1: ' ORDER BY p.tanggal_lapor DESC,p.tanggal_dibuat DESC',
  andP3: ' AND p.id_laporan=?',
  forUpdate1: ' FOR UPDATE',
  selectSiklusTanam1: 'SELECT s.id_siklus FROM siklus_tanam s JOIN lahan l ON l.id_lahan=s.id_lahan WHERE s.id_siklus=? AND s.id_lahan=? AND l.id_pengguna=? AND s.status_siklus=? FOR UPDATE',
  insertLaporanKondisi1: 'INSERT INTO laporan_kondisi (id_siklus,id_lahan,tanggal_lapor,jenis_kondisi,tingkat_keparahan,catatan,foto_url) VALUES (?,?,?,?,?,?,?)',
  updateLaporanKondisi1: 'UPDATE laporan_kondisi SET tanggal_lapor=?,jenis_kondisi=?,tingkat_keparahan=?,catatan=?,foto_url=? WHERE id_laporan=?',
  deleteLaporanKondisi1: 'DELETE FROM laporan_kondisi WHERE id_laporan=?',
};
