module.exports = {
  selectRiwayatPanen1: 'SELECT p.*,ROUND(p.jumlah_hasil_ton-p.estimasi_hasil_ton,3) AS selisih_ton,ROUND((p.jumlah_hasil_ton/NULLIF(p.estimasi_hasil_ton,0))*100,1) AS persentase_pencapaian FROM riwayat_panen p JOIN siklus_tanam s ON s.id_siklus=p.id_siklus AND s.id_lahan=p.id_lahan JOIN lahan l ON l.id_lahan=s.id_lahan WHERE l.id_pengguna=? ORDER BY p.tanggal_panen DESC,p.tanggal_dibuat DESC',
  selectById: 'SELECT p.*,ROUND(p.jumlah_hasil_ton-p.estimasi_hasil_ton,3) AS selisih_ton,ROUND((p.jumlah_hasil_ton/NULLIF(p.estimasi_hasil_ton,0))*100,1) AS persentase_pencapaian FROM riwayat_panen p JOIN siklus_tanam s ON s.id_siklus=p.id_siklus AND s.id_lahan=p.id_lahan JOIN lahan l ON l.id_lahan=s.id_lahan WHERE l.id_pengguna=? AND p.id_panen=?',
  selectSiklusTanam1: 'SELECT s.*,l.nama_lahan,l.luas_lahan,r.produktivitas_referensi FROM siklus_tanam s JOIN lahan l ON l.id_lahan=s.id_lahan LEFT JOIN referensi_komoditas r ON LOWER(r.nama_komoditas)=LOWER(s.komoditas) WHERE s.id_siklus=? AND s.id_lahan=? AND l.id_pengguna=? FOR UPDATE',
  insertRiwayatPanen1: 'INSERT INTO riwayat_panen (id_siklus,id_lahan,nama_lahan,komoditas,luas_lahan,tanggal_panen,jumlah_hasil_ton,estimasi_hasil_ton,catatan) VALUES (?,?,?,?,?,?,?,?,?)',
  updateSiklusTanam1: "UPDATE siklus_tanam SET status_siklus='Selesai' WHERE id_siklus=?",
};
