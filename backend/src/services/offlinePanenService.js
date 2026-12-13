const crypto = require('crypto');
const store = require('../repositories/store');
const queries = require('../repositories/panenQueries');
const v = require('./validation');
const { fail } = require('../middleware/errors');

const UUID_V4_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;

function createOfflinePanenService(repository = store) {
  return async function createPanen(user, body) {
    if (!body || typeof body !== 'object' || Array.isArray(body)) {
      fail(400, 'Data operasi tidak valid.');
    }
    const operationId = body.operation_id;
    if (typeof operationId !== 'string' || !UUID_V4_RE.test(operationId)) {
      fail(400, 'ID operasi tidak valid.');
    }
    const cycle = v.id(body.id_siklus);
    const land = v.id(body.id_lahan);
    const date = v.date(body.tanggal_panen, 'Tanggal panen');
    const hasil = v.decimal(body.jumlah_hasil_ton, 'Hasil panen', 99999.999, 3);
    const catatan = v.text(body.catatan, 'Catatan', 10000, true);
    const payloadHash = crypto
      .createHash('sha256')
      .update(JSON.stringify({ type: 'panen-baru', cycle, land, date, hasil, catatan }))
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

      const created = {
        id_panen: inserted.insertId,
        id_siklus: cycle,
        id_lahan: land,
        estimasi_hasil_ton: estimasi,
      };
      await query(
        'UPDATE offline_operations SET result_json=? WHERE id_pengguna=? AND operation_id=?',
        [JSON.stringify(created), user, operationId]
      );
      return created;
    });
  };
}

module.exports = { createOfflinePanenService, createPanen: createOfflinePanenService() };
