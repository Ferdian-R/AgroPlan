module.exports = {
  insertPengguna1:
    'INSERT INTO pengguna (nama,email,password,nomor_hp,auth_provider,google_sub,email_verified) VALUES (?,?,?,?,?,?,?)',
  selectPengguna1:
    'SELECT id_pengguna,nama,email,nomor_hp,password,auth_provider,google_sub,email_verified,foto_profil FROM pengguna WHERE email = ?',
  selectPenggunaByGoogleSub:
    'SELECT id_pengguna,nama,email,nomor_hp,password,auth_provider,google_sub,email_verified,foto_profil FROM pengguna WHERE google_sub = ?',
  selectPengguna2:
    'SELECT id_pengguna,nama,email,nomor_hp,foto_profil,auth_provider,email_verified,tanggal_dibuat FROM pengguna WHERE id_pengguna = ?',
  selectPenggunaWithPasswordById:
    'SELECT id_pengguna,nama,email,nomor_hp,password,auth_provider,google_sub,email_verified,foto_profil FROM pengguna WHERE id_pengguna = ?',
  updatePenggunaProfile:
    'UPDATE pengguna SET nama = ?, nomor_hp = ? WHERE id_pengguna = ?',
  selectUserPhotosLahan:
    'SELECT foto_lahan FROM lahan WHERE id_pengguna = ? AND foto_lahan IS NOT NULL',
  selectUserPhotosLaporan:
    'SELECT lk.foto_url FROM laporan_kondisi lk JOIN lahan l ON l.id_lahan = lk.id_lahan WHERE l.id_pengguna = ? AND lk.foto_url IS NOT NULL',
  deleteOfflineOperationsByUser:
    'DELETE FROM offline_operations WHERE id_pengguna = ?',
  deletePenggunaById:
    'DELETE FROM pengguna WHERE id_pengguna = ?',
  updatePenggunaPendingRegister:
    'UPDATE pengguna SET nama = ?, password = ?, nomor_hp = ? WHERE id_pengguna = ? AND email_verified = 0',
  updatePenggunaVerified:
    'UPDATE pengguna SET email_verified = 1 WHERE id_pengguna = ?',
  updatePenggunaGoogleLink:
    'UPDATE pengguna SET google_sub = ?, email_verified = 1, foto_profil = COALESCE(foto_profil, ?) WHERE id_pengguna = ?',
  updatePenggunaPassword:
    'UPDATE pengguna SET password = ?, email_verified = 1 WHERE id_pengguna = ?',
  invalidateOtp:
    'UPDATE auth_otp SET used_at = NOW() WHERE email = ? AND tujuan = ? AND used_at IS NULL',
  insertOtp:
    'INSERT INTO auth_otp (email, tujuan, kode_hash, expires_at) VALUES (?, ?, ?, DATE_ADD(NOW(), INTERVAL 10 MINUTE))',
  selectLatestActiveOtp:
    'SELECT id_otp, email, tujuan, kode_hash, expires_at, attempts FROM auth_otp WHERE email = ? AND tujuan = ? AND used_at IS NULL ORDER BY id_otp DESC LIMIT 1',
  incrementOtpAttempts:
    'UPDATE auth_otp SET attempts = attempts + 1 WHERE id_otp = ?',
  markOtpUsed:
    'UPDATE auth_otp SET used_at = NOW() WHERE id_otp = ?',
};
