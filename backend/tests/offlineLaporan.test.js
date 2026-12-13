const { test, after } = require('node:test');
const assert = require('node:assert/strict');
const { createOfflineLaporanService } = require('../src/services/offlineLaporanService');
const db = require('../src/config/db');
after(() => db.end());

function setup() {
  let op, report, photoCount = 0;
  const deleted = [];
  const repository = {
    transaction: async fn => fn({}),
    query: async (sql, params) => {
      if (sql.startsWith('INSERT INTO offline_operations')) { op ??= { payload_hash: params[2], result_json: null }; return {}; }
      if (sql.startsWith('SELECT payload_hash')) return [op];
      if (sql.startsWith('SELECT s.id_siklus')) return params[2] === 1 ? [{ id_siklus: 2 }] : [];
      if (sql.startsWith('INSERT INTO laporan_kondisi')) { report = { id_laporan: 10, foto_url: params[6] }; return { insertId: 10 }; }
      if (sql.startsWith('SELECT p.*')) return [report];
      if (sql.startsWith('UPDATE offline_operations')) { op.result_json = params[0]; return {}; }
      throw Error('Unexpected query');
    },
  };
  const photoStore = {
    savePhoto: async file => file ? `foto${++photoCount}.png` : null,
    erase: async path => deleted.push(path),
  };
  return { create: createOfflineLaporanService(repository, photoStore), deleted };
}

const data = { operation_id: 'c2425d83-07c0-44f5-94fb-f1bdc6d618b0', id_lahan: 1, id_siklus: 2,
  tanggal_lapor: '2026-01-01', jenis_kondisi: 'Hama', tingkat_keparahan: 'Rendah', catatan: 'Hama ringan' };

test('retry laporan dengan foto menghasilkan laporan yang sama dan membersihkan salinan duplikat', async () => {
  const { create, deleted } = setup();
  const file = { buffer: Buffer.from('foto') };
  const first = await create(1, data, file);
  assert.deepEqual(await create(1, data, file), first);
  assert.deepEqual(deleted, ['foto2.png']);
  await assert.rejects(create(1, { ...data, catatan: 'Berbeda' }, file), e => e.status === 409);
});

test('siklus yang tidak dimiliki pengguna ditolak', async () => {
  const { create } = setup();
  await assert.rejects(create(2, data, null), e => e.status === 409 && e.errorCode === 'OFFLINE_CONFLICT');
});
