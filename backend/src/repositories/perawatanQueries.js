module.exports = {
  selectJadwalPerawatan1: 'SELECT j.*,l.nama_lahan,s.komoditas FROM jadwal_perawatan j JOIN siklus_tanam s ON s.id_siklus=j.id_siklus AND s.id_lahan=j.id_lahan JOIN lahan l ON l.id_lahan=s.id_lahan WHERE l.id_pengguna=?',
  andJ1: ' AND j.id_lahan=?',
  andJ2: ' AND j.id_siklus=?',
  andJ3: ' AND j.status_pelaksanaan=?',
  andId: ' AND j.id_jadwal=?',
  updateDetail: 'UPDATE jadwal_perawatan j JOIN siklus_tanam s ON s.id_siklus=j.id_siklus AND s.id_lahan=j.id_lahan JOIN lahan l ON l.id_lahan=s.id_lahan SET j.nama_kegiatan=?,j.jenis_perawatan=?,j.tanggal_pelaksanaan=?,j.catatan=? WHERE j.id_jadwal=? AND l.id_pengguna=?',
  orderBy1: ' ORDER BY COALESCE(j.tanggal_ditunda,j.tanggal_pelaksanaan)',
  selectSiklusTanam1: 'SELECT s.id_siklus FROM siklus_tanam s JOIN lahan l ON l.id_lahan=s.id_lahan WHERE s.id_siklus=? AND s.id_lahan=? AND l.id_pengguna=? AND s.status_siklus=? FOR UPDATE',
  insertJadwalPerawatan1: "INSERT INTO jadwal_perawatan (id_siklus,id_lahan,nama_kegiatan,jenis_perawatan,tanggal_pelaksanaan,status_pelaksanaan,catatan) VALUES (?,?,?,?,?,'Belum',?)",
  updateJadwalPerawatan1: 'UPDATE jadwal_perawatan j JOIN siklus_tanam s ON s.id_siklus=j.id_siklus AND s.id_lahan=j.id_lahan JOIN lahan l ON l.id_lahan=s.id_lahan SET j.status_pelaksanaan=?,j.tanggal_ditunda=? WHERE j.id_jadwal=? AND l.id_pengguna=?',
  deleteJadwalPerawatan1: 'DELETE j FROM jadwal_perawatan j JOIN siklus_tanam s ON s.id_siklus=j.id_siklus AND s.id_lahan=j.id_lahan JOIN lahan l ON l.id_lahan=s.id_lahan WHERE j.id_jadwal=? AND l.id_pengguna=?',
  selectLahan1: "SELECT l.id_lahan,l.nama_lahan,l.luas_lahan,s.id_siklus,s.komoditas,r.produktivitas_referensi,r.wilayah_acuan,r.sumber_data,r.status_verifikasi,ROUND(l.luas_lahan*r.produktivitas_referensi,3) AS estimasi_hasil_ton FROM lahan l JOIN siklus_tanam s ON s.id_lahan=l.id_lahan AND s.status_siklus='Berjalan' JOIN referensi_komoditas r ON LOWER(r.nama_komoditas)=LOWER(s.komoditas) WHERE l.id_pengguna=?",
};
