const crypto = require('crypto');
const store = require('../repositories/store');
const queries = require('../repositories/lahanQueries');
const laporanPhotos = require('./laporanService');
const v = require('./validation');
const { fail } = require('../middleware/errors');

const UUID_V4_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;

// Operasi awal hanya mengubah metadata lahan yang sudah ada. Foto dan data
// yang berkaitan tidak disentuh. Semua pemeriksaan dan perubahan atomik.
function createOfflineLahanService(repository = store) {
  return async function editLahan(user, body) {
    if (!body || typeof body !== 'object' || Array.isArray(body)) {
      fail(400, 'Data operasi tidak valid.');
    }
    const operationId = body.operation_id;
    if (typeof operationId !== 'string' ||
        !/^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(operationId)) {
      fail(400, 'ID operasi tidak valid.');
    }
    const id = v.id(body.id_lahan);
    if (!body.sebelum || !body.perubahan) fail(400, 'Data sebelum dan perubahan harus tersedia.');
    const parse = (value) => ({
      nama_lahan: v.text(value.nama_lahan, 'Nama lahan', 100),
      lokasi: v.text(value.lokasi, 'Lokasi', 200),
      luas_lahan: v.decimal(value.luas_lahan, 'Luas lahan', 999999.99, 2),
    });
    const sebelum = parse(body.sebelum);
    const perubahan = parse(body.perubahan);
    const payloadHash = crypto.createHash('sha256')
      .update(JSON.stringify({ id, sebelum, perubahan })).digest('hex');

    return repository.transaction(async (connection) => {
      const query = (sql, params) => repository.query(sql, params, connection);
      await query('INSERT INTO offline_operations (id_pengguna, operation_id, payload_hash) VALUES (?,?,?) ON DUPLICATE KEY UPDATE operation_id=operation_id',
        [user, operationId, payloadHash]);
      const operations = await query('SELECT payload_hash, result_json FROM offline_operations WHERE id_pengguna=? AND operation_id=? FOR UPDATE', [user, operationId]);
      const operation = operations[0];
      if (operation.payload_hash !== payloadHash) fail(409, 'ID operasi sudah digunakan untuk perubahan lain.', 'OPERATION_ID_REUSED');
      if (operation.result_json != null) {
        return typeof operation.result_json === 'string' ? JSON.parse(operation.result_json) : operation.result_json;
      }

      const rows = await query(queries.selectLahanForUpdate, [id, user]);
      if (!rows.length) fail(409, 'Lahan sudah tidak tersedia. Perubahan belum diterapkan.', 'OFFLINE_CONFLICT');
      const old = rows[0];
      if (old.nama_lahan !== sebelum.nama_lahan || old.lokasi !== sebelum.lokasi ||
          Number(old.luas_lahan) !== Number(sebelum.luas_lahan)) {
        fail(409, 'Lahan telah berubah di server. Perubahan belum diterapkan.', 'OFFLINE_CONFLICT');
      }
      await query('UPDATE lahan SET nama_lahan=?, lokasi=?, luas_lahan=? WHERE id_lahan=? AND id_pengguna=?',
        [perubahan.nama_lahan, perubahan.lokasi, perubahan.luas_lahan, id, user]);
      const updated = (await query(queries.selectLahan1, [id, user]))[0];
      await query('UPDATE offline_operations SET result_json=? WHERE id_pengguna=? AND operation_id=?',
        [JSON.stringify(updated), user, operationId]);
      return updated;
    });
  };
}

function createOfflineLahanCreateService(repository = store, photoStore = laporanPhotos) {
  return async function createLahan(user, body, file) {
    if (!body || typeof body !== 'object' || Array.isArray(body)) {
      fail(400, 'Data operasi tidak valid.');
    }
    const operationId = body.operation_id;
    if (typeof operationId !== 'string' || !UUID_V4_RE.test(operationId)) {
      fail(400, 'ID operasi tidak valid.');
    }
    const nama = v.text(body.nama_lahan, 'Nama lahan', 100);
    const lokasi = v.text(body.lokasi, 'Lokasi', 200);
    const luas = v.decimal(body.luas_lahan, 'Luas lahan', 999999.99, 2);
    const jenisTanah = v.text(body.jenis_tanah, 'Jenis tanah', 50, true) || 'Aluvial';
    const komoditas = v.text(body.komoditas_utama, 'Komoditas', 50, true) || 'Belum Ditanami';
    const deskripsi = v.text(body.deskripsi, 'Deskripsi', 10000, true);
    const photoHash = file ? crypto.createHash('sha256').update(file.buffer).digest('hex') : null;
    const payloadHash = crypto
      .createHash('sha256')
      .update(JSON.stringify({ type: 'lahan-baru', nama, lokasi, luas, jenisTanah, komoditas, deskripsi, photoHash }))
      .digest('hex');

    const photo = await photoStore.savePhoto(file);
    let reused = false;
    let rejectedBeforeCommit = false;
    let result;
    try {
      result = await repository.transaction(async (connection) => {
        try {
          const query = (sql, params) => repository.query(sql, params, connection);
          await query(
            'INSERT INTO offline_operations (id_pengguna, operation_id, payload_hash) VALUES (?,?,?) ON DUPLICATE KEY UPDATE operation_id=operation_id',
            [user, operationId, payloadHash]
          );
          const [operation] = await query(
            'SELECT payload_hash, result_json FROM offline_operations WHERE id_pengguna=? AND operation_id=? FOR UPDATE',
            [user, operationId]
          );
          if (operation.payload_hash !== payloadHash) {
            fail(409, 'ID operasi sudah digunakan untuk perubahan lain.', 'OPERATION_ID_REUSED');
          }
          if (operation.result_json != null) {
            reused = true;
            return typeof operation.result_json === 'string'
              ? JSON.parse(operation.result_json)
              : operation.result_json;
          }
          const inserted = await query(queries.insertLahan1, [
            user,
            nama,
            lokasi,
            luas,
            jenisTanah,
            komoditas,
            deskripsi,
            photo,
          ]);
          const [created] = await query(queries.selectLahan1, [inserted.insertId, user]);
          await query(
            'UPDATE offline_operations SET result_json=? WHERE id_pengguna=? AND operation_id=?',
            [JSON.stringify(created), user, operationId]
          );
          return created;
        } catch (err) {
          rejectedBeforeCommit = true;
          throw err;
        }
      });
    } catch (err) {
      if (rejectedBeforeCommit && photo) await photoStore.erase(photo);
      throw err;
    }
    if (reused && photo) await photoStore.erase(photo);
    return result;
  };
}

module.exports = {
  createOfflineLahanService,
  createOfflineLahanCreateService,
  editLahan: createOfflineLahanService(),
  createLahan: createOfflineLahanCreateService(),
};
