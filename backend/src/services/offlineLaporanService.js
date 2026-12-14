const store = require('../repositories/store');
const queries = require('../repositories/laporanQueries');
const photos = require('./laporanService');
const v = require('./validation');
const { fail } = require('../middleware/errors');
const {
  validateOperationRequest,
  hashPayload,
  hashFileBuffer,
  executeIdempotentPhotoTransaction,
} = require('./offlineOperationHelper');

function createOfflineLaporanService(repository = store, photoStore = photos) {
  return async (user, body, file) => {
    const op = validateOperationRequest(body);
    const land = v.id(body.id_lahan);
    const cycle = v.id(body.id_siklus);
    const date = v.date(body.tanggal_lapor, 'Tanggal laporan');
    const kind = v.text(body.jenis_kondisi, 'Kondisi', 50);
    const severity = v.choice(body.tingkat_keparahan, 'Tingkat keparahan', ['Rendah', 'Sedang', 'Tinggi']);
    const note = v.text(body.catatan, 'Catatan', 10000, true) || '';
    const photoHash = hashFileBuffer(file);
    const payloadHash = hashPayload({
      type: 'laporan-baru',
      land,
      cycle,
      date,
      kind,
      severity,
      note,
      photoHash,
    });

    return executeIdempotentPhotoTransaction({
      repository,
      photoStore,
      user,
      operationId: op,
      payloadHash,
      file,
      execute: async (query, photo) => {
        const [active] = await query(queries.selectSiklusTanam1, [cycle, land, user, 'Berjalan']);
        if (!active) {
          fail(409, 'Lahan atau siklus aktif tidak tersedia. Laporan belum dikirim.', 'OFFLINE_CONFLICT');
        }
        const inserted = await query(queries.insertLaporanKondisi1, [
          cycle,
          land,
          date,
          kind,
          severity,
          note,
          photo,
        ]);
        const [report] = await query(queries.selectLaporanKondisi1 + queries.andP3, [
          user,
          inserted.insertId,
        ]);
        return report;
      },
    });
  };
}

module.exports = { createOfflineLaporanService, create: createOfflineLaporanService() };
