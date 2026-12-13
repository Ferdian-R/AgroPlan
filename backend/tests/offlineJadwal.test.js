const { test, after } = require('node:test');
const assert = require('node:assert/strict');
const { createOfflineJadwalService } = require('../src/services/offlineJadwalService');
const db = require('../src/config/db');

after(() => db.end());

function repository() {
  let operation;
  let row = { id_jadwal: 1, status_pelaksanaan: 'Belum', tanggal_pelaksanaan: '2026-06-01', tanggal_ditunda: null };
  return {
    transaction: async fn => {
      const oldRow = { ...row }, oldOperation = operation && { ...operation };
      try { return await fn({}); }
      catch (error) { row = oldRow; operation = oldOperation; throw error; }
    },
    query: async (sql, params) => {
      if (sql.startsWith('INSERT INTO offline_operations')) { operation ??= { payload_hash: params[2], result_json: null }; return {}; }
      if (sql.startsWith('SELECT payload_hash')) return [operation];
      if (sql.startsWith('SELECT j.*')) return params[0] === 1 && params[1] === 1 ? [{ ...row }] : [];
      if (sql.startsWith('UPDATE jadwal_perawatan')) { row.status_pelaksanaan = params[0]; row.tanggal_ditunda = params[1]; return { affectedRows: 1 }; }
      if (sql.startsWith('UPDATE offline_operations')) { operation.result_json = params[0]; return {}; }
      throw Error(`Unexpected query: ${sql}`);
    },
  };
}

const body = {
  operation_id: '14bbc9d0-d941-44aa-8e19-3950afb35b80', id_jadwal: 1,
  sebelum: { status_pelaksanaan: 'Belum', tanggal_pelaksanaan: '2026-06-01', tanggal_ditunda: null },
  perubahan: { status_pelaksanaan: 'Ditunda', tanggal_ditunda: '2026-06-03' },
};

test('status jadwal dapat diulang tanpa mengubah hasil', async () => {
  const update = createOfflineJadwalService(repository());
  const result = await update(1, body);
  assert.equal(result.status_pelaksanaan, 'Ditunda');
  assert.equal(result.tanggal_ditunda, '2026-06-03');
  assert.deepEqual(await update(1, body), result);
  await assert.rejects(update(1, { ...body, perubahan: { status_pelaksanaan: 'Selesai' } }), e => e.status === 409 && e.errorCode === 'OPERATION_ID_REUSED');
});

test('status jadwal menolak konflik tanggal dan akses pengguna lain', async () => {
  const update = createOfflineJadwalService(repository());
  await assert.rejects(update(1, { ...body, sebelum: { ...body.sebelum, tanggal_pelaksanaan: '2026-06-02' } }), e => e.status === 409 && e.errorCode === 'OFFLINE_CONFLICT');
  await assert.rejects(update(2, body), e => e.status === 409 && e.errorCode === 'OFFLINE_CONFLICT');
});
