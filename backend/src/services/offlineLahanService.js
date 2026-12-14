const store = require('../repositories/store');
const queries = require('../repositories/lahanQueries');
const laporanPhotos = require('./laporanService');
const v = require('./validation');
const { fail } = require('../middleware/errors');
const {
  validateOperationRequest,
  hashPayload,
  hashFileBuffer,
  executeIdempotentTransaction,
  executeIdempotentPhotoTransaction,
} = require('./offlineOperationHelper');

// Operasi edit hanya mengubah metadata lahan (nama, lokasi, luas) secara atomik.
function createOfflineLahanService(repository = store) {
  return async function editLahan(user, body) {
    const operationId = validateOperationRequest(body);
    const id = v.id(body.id_lahan);
    if (!body.sebelum || !body.perubahan) {
      fail(400, 'Data sebelum dan perubahan harus tersedia.');
    }

    const parseLahanFields = (value) => ({
      nama_lahan: v.text(value.nama_lahan, 'Nama lahan', 100),
      lokasi: v.text(value.lokasi, 'Lokasi', 200),
      luas_lahan: v.decimal(value.luas_lahan, 'Luas lahan', 999999.99, 2),
    });

    const sebelum = parseLahanFields(body.sebelum);
    const perubahan = parseLahanFields(body.perubahan);
    const payloadHash = hashPayload({ id, sebelum, perubahan });

    const { result } = await executeIdempotentTransaction({
      repository,
      user,
      operationId,
      payloadHash,
      execute: async (query) => {
        const rows = await query(queries.selectLahanForUpdate, [id, user]);
        if (!rows.length) {
          fail(409, 'Lahan sudah tidak tersedia. Perubahan belum diterapkan.', 'OFFLINE_CONFLICT');
        }
        const old = rows[0];
        if (
          old.nama_lahan !== sebelum.nama_lahan ||
          old.lokasi !== sebelum.lokasi ||
          Number(old.luas_lahan) !== Number(sebelum.luas_lahan)
        ) {
          fail(409, 'Lahan telah berubah di server. Perubahan belum diterapkan.', 'OFFLINE_CONFLICT');
        }
        await query(
          'UPDATE lahan SET nama_lahan=?, lokasi=?, luas_lahan=? WHERE id_lahan=? AND id_pengguna=?',
          [perubahan.nama_lahan, perubahan.lokasi, perubahan.luas_lahan, id, user]
        );
        const [updated] = await query(queries.selectLahan1, [id, user]);
        return updated;
      },
    });
    return result;
  };
}

function createOfflineLahanCreateService(repository = store, photoStore = laporanPhotos) {
  return async function createLahan(user, body, file) {
    const operationId = validateOperationRequest(body);
    const nama = v.text(body.nama_lahan, 'Nama lahan', 100);
    const lokasi = v.text(body.lokasi, 'Lokasi', 200);
    const luas = v.decimal(body.luas_lahan, 'Luas lahan', 999999.99, 2);
    const jenisTanah = v.text(body.jenis_tanah, 'Jenis tanah', 50, true) || 'Aluvial';
    const komoditas = v.text(body.komoditas_utama, 'Komoditas', 50, true) || 'Belum Ditanami';
    const deskripsi = v.text(body.deskripsi, 'Deskripsi', 10000, true);
    const photoHash = hashFileBuffer(file);
    const payloadHash = hashPayload({
      type: 'lahan-baru',
      nama,
      lokasi,
      luas,
      jenisTanah,
      komoditas,
      deskripsi,
      photoHash,
    });

    return executeIdempotentPhotoTransaction({
      repository,
      photoStore,
      user,
      operationId,
      payloadHash,
      file,
      execute: async (query, photo) => {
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
        return created;
      },
    });
  };
}

module.exports = {
  createOfflineLahanService,
  createOfflineLahanCreateService,
  editLahan: createOfflineLahanService(),
  createLahan: createOfflineLahanCreateService(),
};
