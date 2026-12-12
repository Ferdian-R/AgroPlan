module.exports = {
  selectSiklusTanam1: 'SELECT l.*, (SELECT COUNT(*) FROM siklus_tanam s WHERE s.id_lahan=l.id_lahan AND s.status_siklus=?) AS jumlah_siklus_aktif FROM lahan l WHERE l.id_pengguna=? ORDER BY l.tanggal_dibuat DESC',
  selectLahan1: 'SELECT * FROM lahan WHERE id_lahan=? AND id_pengguna=?',
  insertLahan1: 'INSERT INTO lahan (id_pengguna,nama_lahan,lokasi,luas_lahan,jenis_tanah,komoditas_utama,deskripsi,foto_lahan) VALUES (?,?,?,?,?,?,?,?)',
  updateLahan1: 'UPDATE lahan SET nama_lahan=?,lokasi=?,luas_lahan=?,jenis_tanah=?,komoditas_utama=?,deskripsi=?,foto_lahan=? WHERE id_lahan=? AND id_pengguna=?',
  selectLahanForUpdate: 'SELECT * FROM lahan WHERE id_lahan=? AND id_pengguna=? FOR UPDATE',
  selectLahan2: 'SELECT id_lahan FROM lahan WHERE id_lahan=? AND id_pengguna=? FOR UPDATE',
  selectLaporanKondisi1: 'SELECT foto_url FROM laporan_kondisi WHERE id_lahan=?',
  deleteLahan1: 'DELETE FROM lahan WHERE id_lahan=? AND id_pengguna=?',
};
