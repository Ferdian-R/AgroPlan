const queries = require('../repositories/lahanQueries');
const store = require('../repositories/store');
const { erase, savePhoto, safePhotoPath } = require('./laporanService');
const fs = require('fs/promises');
const v = require('./validation');
const { fail } = require('../middleware/errors');
const query = (...args) => store.query(...args);

exports.list = user => query(queries.selectSiklusTanam1, ['Berjalan', user]);
exports.get = async (user, id) => {
  const rows = await query(queries.selectLahan1, [v.id(id), user]);
  if (!rows.length) fail(404, 'Lahan tidak ditemukan.');
  return rows[0];
};
exports.create = async (user, body, file) => {
  const nama = v.text(body.nama_lahan, 'Nama laahan', 100);
  const lokasi = v.text(body.lokasi, 'Lokasi', 200);
  const luas = v.decimal(body.luas_lahan, 'Luas lahan', 999999.99, 2);
  let photo;
  try {
    photo = await savePhoto(file);
    return await store.transaction(async c => {
      const result = await query(queries.insertLahan1, [user, nama, lokasi, luas, v.text(body.jenis_tanah, 'Jenis tanah', 50, true) || 'Aluvial', v.text(body.komoditas_utama, 'Komoditas', 50, true) || 'Padi', v.text(body.deskripsi, 'Deskripsi', 10000, true), photo], c);
      const rows = await query(queries.selectLahan1, [result.insertId, user], c);
      if (!rows.length) fail(404, 'Lahan tidak ditemukan.');
      return rows[0];
    });
  } catch (e) { await erase(photo); throw e; }
};
exports.update = async (user, id, body, file) => {
  let photo, oldPhoto, result;
  try {
    photo = await savePhoto(file);
    result = await store.transaction(async c => {
      const rows = await query(queries.selectLahanForUpdate, [v.id(id), user], c);
      if (!rows.length) fail(404, 'Lahan tidak ditemukan.');
      const old = rows[0]; oldPhoto = old.foto_lahan;
      const val = (key, field, max) => body[key] === undefined ? old[key] : v.text(body[key], field, max);
      const nextPhoto = photo || ((body.hapus_foto === 'true' || body.hapus_foto === true) ? null : oldPhoto);
      await query(queries.updateLahan1, [val('nama_lahan', 'Nama', 100), val('lokasi', 'Lokasi', 200), body.luas_lahan === undefined ? old.luas_lahan : v.decimal(body.luas_lahan, 'Luas', 999999.99, 2), val('jenis_tanah', 'Jenis tanah', 50), val('komoditas_utama', 'Komoditas', 50), body.deskripsi === undefined ? old.deskripsi : v.text(body.deskripsi, 'Deskripsi', 10000, true), nextPhoto, v.id(id), user], c);
      return { ...old, foto_lahan: nextPhoto };
    });
  } catch (e) { await erase(photo); throw e; }
  if (oldPhoto && oldPhoto !== result.foto_lahan) await erase(oldPhoto);
  return exports.get(user, id);
};
exports.photo = async (user, id) => {
  const row = await exports.get(user, id);
  const p = safePhotoPath(row.foto_lahan);
  if (!p) fail(404, 'Foto tidak ditemukan.');
  try { await fs.access(p); } catch (_) { fail(404, 'Foto tidak ditemukan.'); }
  return p;
};
exports.remove = async (user, id) => {
  const photos = await store.transaction(async c => {
    const rows = await query(queries.selectLahanForUpdate, [v.id(id), user], c);
    if (!rows.length) fail(404, 'Lahan tidak ditemukan.');
    const files = await query(queries.selectLaporanKondisi1, [v.id(id)], c);
    await query(queries.deleteLahan1, [v.id(id), user], c);
    return [rows[0].foto_lahan, ...files.map(f => f.foto_url)];
  });
  for (const file of photos) await erase(file);
};
