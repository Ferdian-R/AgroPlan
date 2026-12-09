module.exports = {
  insertPengguna1: 'INSERT INTO pengguna (nama,email,password,nomor_hp) VALUES (?,?,?,?)',
  selectPengguna1: 'SELECT id_pengguna,nama,email,nomor_hp,password FROM pengguna WHERE email = ?',
  selectPengguna2: 'SELECT id_pengguna,nama,email,nomor_hp,foto_profil,tanggal_dibuat FROM pengguna WHERE id_pengguna = ?',
};
