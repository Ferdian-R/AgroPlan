const store = require('../repositories/store');
const queries = require('../repositories/panenQueries');
const v = require('./validation');
const { fail } = require('../middleware/errors');
const {
  validateOperationRequest,
  hashPayload,
  executeIdempotentTransaction,
} = require('./offlineOperationHelper');

function createOfflinePanenService(repository = store) {
  return async function createPanen(user, body) {
    const operationId = validateOperationRequest(body);
    const cycle = v.id(body.id_siklus);
    const land = v.id(body.id_lahan);
    const date = v.date(body.tanggal_panen, 'Tanggal panen');
    const hasil = v.decimal(body.jumlah_hasil_ton, 'Hasil panen', 99999.999, 3);
    const catatan = v.text(body.catatan, 'Catatan', 10000, true);
    const payloadHash = hashPayload({ type: 'panen-baru', cycle, land, date, hasil, catatan });

    const { result } = await executeIdempotentTransaction({
      repository,
      user,
      operationId,
      payloadHash,
      execute: async (query) => {
        const rows = await query(queries.selectSiklusTanam1, [cycle, land, user]);
        if (!rows.length) {
          fail(409, 'Siklus tanam sudah tidak tersedia di server.', 'OFFLINE_CONFLICT');
        }
        const s = rows[0];
        if (s.status_siklus !== 'Berjalan') {
          fail(409, 'Siklus tanam sudah selesai di server.', 'OFFLINE_CONFLICT');
        }
        if (date < (s.tanggal_tanam_aktual || s.tanggal_rencana_tanam)) {
          fail(400, 'Tanggal panen tidak boleh sebelum tanggal tanam.');
        }
        if (s.produktivitas_referensi == null) {
          fail(409, 'Referensi produktivitas tidak tersedia.', 'OFFLINE_CONFLICT');
        }
        const estimasi = Number((Number(s.luas_lahan) * Number(s.produktivitas_referensi)).toFixed(3));
        if (estimasi > 99999.999) {
          fail(409, 'Estimasi melebihi kapasitas penyimpanan panen.', 'OFFLINE_CONFLICT');
        }

        const inserted = await query(queries.insertRiwayatPanen1, [
          cycle,
          land,
          s.nama_lahan,
          s.komoditas,
          s.luas_lahan,
          date,
          hasil,
          estimasi,
          catatan,
        ]);
        await query(queries.updateSiklusTanam1, [cycle]);

        return {
          id_panen: inserted.insertId,
          id_siklus: cycle,
          id_lahan: land,
          estimasi_hasil_ton: estimasi,
        };
      },
    });
    return result;
  };
}

module.exports = { createOfflinePanenService, createPanen: createOfflinePanenService() };
