const crypto = require('crypto');
const store = require('../repositories/store');
const queries = require('../repositories/perawatanQueries');
const v = require('./validation');
const { fail } = require('../middleware/errors');

function createOfflineJadwalService(repository = store) {
  return async (user, body) => {
    if (!body || typeof body !== 'object' || Array.isArray(body)) fail(400, 'Data operasi tidak valid.');
    const operationId = body.operation_id;
    if (typeof operationId !== 'string' || !/^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(operationId)) fail(400, 'ID operasi tidak valid.');
    const id = v.id(body.id_jadwal);
    if (!body.sebelum || !body.perubahan) fail(400, 'Data sebelum dan perubahan harus tersedia.');
    const parse = (data, includeDate) => {
      const status = v.choice(data.status_pelaksanaan, 'Status', ['Belum', 'Selesai', 'Ditunda']);
      return {
        status_pelaksanaan: status,
        tanggal_ditunda: status === 'Ditunda' ? v.date(data.tanggal_ditunda, 'Tanggal tunda') : null,
        ...(includeDate ? { tanggal_pelaksanaan: v.date(data.tanggal_pelaksanaan, 'Tanggal pelaksanaan') } : {}),
      };
    };
    const sebelum = parse(body.sebelum, true);
    const perubahan = parse(body.perubahan, false);
    const hash = crypto.createHash('sha256').update(JSON.stringify({ type: 'jadwal-status', id, sebelum, perubahan })).digest('hex');
    return repository.transaction(async (connection) => {
      const query = (sql, params) => repository.query(sql, params, connection);
      await query('INSERT INTO offline_operations (id_pengguna, operation_id, payload_hash) VALUES (?,?,?) ON DUPLICATE KEY UPDATE operation_id=operation_id', [user, operationId, hash]);
      const [operation] = await query('SELECT payload_hash, result_json FROM offline_operations WHERE id_pengguna=? AND operation_id=? FOR UPDATE', [user, operationId]);
      if (operation.payload_hash !== hash) fail(409, 'ID operasi sudah digunakan untuk perubahan lain.', 'OPERATION_ID_REUSED');
      if (operation.result_json != null) return typeof operation.result_json === 'string' ? JSON.parse(operation.result_json) : operation.result_json;
      const [old] = await query(queries.selectJadwalPerawatan1 + queries.andId + ' FOR UPDATE', [user, id]);
      if (!old || old.status_pelaksanaan !== sebelum.status_pelaksanaan ||
          (old.tanggal_ditunda || null) !== sebelum.tanggal_ditunda ||
          old.tanggal_pelaksanaan !== sebelum.tanggal_pelaksanaan) {
        fail(409, 'Jadwal telah berubah atau tidak tersedia. Perubahan belum diterapkan.', 'OFFLINE_CONFLICT');
      }
      await query(queries.updateJadwalPerawatan1, [perubahan.status_pelaksanaan, perubahan.tanggal_ditunda, id, user]);
      const [updated] = await query(queries.selectJadwalPerawatan1 + queries.andId, [user, id]);
      await query('UPDATE offline_operations SET result_json=? WHERE id_pengguna=? AND operation_id=?', [JSON.stringify(updated), user, operationId]);
      return updated;
    });
  };
}

module.exports = { createOfflineJadwalService, changeStatus: createOfflineJadwalService() };
