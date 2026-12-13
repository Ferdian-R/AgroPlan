const crypto = require('crypto');
const store = require('../repositories/store');
const queries = require('../repositories/siklusQueries');
const v = require('./validation');
const { fail } = require('../middleware/errors');

const UUID_V4_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;

function createOfflineSiklusService(repository = store) {
  return async function createSiklus(user, body) {
    if (!body || typeof body !== 'object' || Array.isArray(body)) {
      fail(400, 'Data operasi tidak valid.');
    }
    const operationId = body.operation_id;
    if (typeof operationId !== 'string' || !UUID_V4_RE.test(operationId)) {
      fail(400, 'ID operasi tidak valid.');
    }
    const land = v.id(body.id_lahan);
    const komoditas = v.text(body.komoditas, 'Komoditas', 50);
    const rencana = v.date(body.tanggal_rencana_tanam, 'Tanggal rencana');
    const aktual = body.tanggal_tanam_aktual
      ? v.date(body.tanggal_tanam_aktual, 'Tanggal aktual')
      : null;
    const catatan = v.text(body.catatan, 'Catatan', 10000, true);
    const payloadHash = crypto
      .createHash('sha256')
      .update(JSON.stringify({ type: 'siklus-baru', land, komoditas, rencana, aktual, catatan }))
      .digest('hex');

    return repository.transaction(async (connection) => {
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
        return typeof operation.result_json === 'string'
          ? JSON.parse(operation.result_json)
          : operation.result_json;
      }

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
      await query(
        'UPDATE offline_operations SET result_json=? WHERE id_pengguna=? AND operation_id=?',
        [JSON.stringify(created), user, operationId]
      );
      return created;
    });
  };
}

module.exports = { createOfflineSiklusService, createSiklus: createOfflineSiklusService() };
