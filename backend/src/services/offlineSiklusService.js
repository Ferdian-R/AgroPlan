const store = require('../repositories/store');
const queries = require('../repositories/siklusQueries');
const v = require('./validation');
const { fail } = require('../middleware/errors');
const {
  validateOperationRequest,
  hashPayload,
  executeIdempotentTransaction,
} = require('./offlineOperationHelper');

function createOfflineSiklusService(repository = store) {
  return async function createSiklus(user, body) {
    const operationId = validateOperationRequest(body);
    const land = v.id(body.id_lahan);
    const komoditas = v.text(body.komoditas, 'Komoditas', 50);
    const rencana = v.date(body.tanggal_rencana_tanam, 'Tanggal rencana');
    const aktual = body.tanggal_tanam_aktual
      ? v.date(body.tanggal_tanam_aktual, 'Tanggal aktual')
      : null;
    const catatan = v.text(body.catatan, 'Catatan', 10000, true);
    const payloadHash = hashPayload({ type: 'siklus-baru', land, komoditas, rencana, aktual, catatan });

    const { result } = await executeIdempotentTransaction({
      repository,
      user,
      operationId,
      payloadHash,
      execute: async (query) => {
        const lahanRows = await query(queries.selectLahan1, [land, user]);
        if (!lahanRows.length) {
          fail(409, 'Lahan sudah tidak tersedia di server.', 'OFFLINE_CONFLICT');
        }
        const refRows = await query(queries.selectReferensiKomoditas1, [komoditas]);
        if (!refRows.length) {
          fail(400, 'Komoditas tidak didukung.');
        }

        const inserted = await query(queries.insertSiklusTanam1, [
          land,
          refRows[0].nama_komoditas,
          rencana,
          aktual,
          catatan,
        ]);
        await query(queries.insertJadwalPerawatan1, [
          inserted.insertId,
          land,
          aktual || rencana,
          refRows[0].id_komoditas,
        ]);
        const [created] = await query(queries.selectSiklusTanam1, [inserted.insertId, user]);
        return created;
      },
    });
    return result;
  };
}

module.exports = { createOfflineSiklusService, createSiklus: createOfflineSiklusService() };
