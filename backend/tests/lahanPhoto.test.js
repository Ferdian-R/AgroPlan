process.env.JWT_SECRET = 'test-only-012345678901234567890123456789';
const { test, after } = require('node:test');
const assert = require('node:assert/strict');
const jwt = require('jsonwebtoken');
const store = require('../src/repositories/store');
const app = require('../src/app');
const server = app.listen(0, '127.0.0.1');
after(async () => { await new Promise(resolve => server.close(resolve)); await store.db.end(); });
const headers = id => ({ Authorization: `Bearer ${jwt.sign({}, process.env.JWT_SECRET, { subject: String(id) })}` });
const url = path => `http://127.0.0.1:${server.address().port}${path}`;

test('foto lahan tersimpan, hanya pemilik dapat membaca, dan dapat dihapus', async () => {
  const oldQuery = store.query, oldTransaction = store.transaction;
  let row;
  store.transaction = async fn => fn({});
  store.query = async (sql, params) => {
    if (sql.startsWith('INSERT INTO lahan')) {
      row = { id_lahan: 9, id_pengguna: params[0], nama_lahan: params[1], lokasi: params[2], luas_lahan: params[3], jenis_tanah: params[4], komoditas_utama: params[5], deskripsi: params[6], foto_lahan: params[7] };
      return { insertId: 9 };
    }
    if (sql.startsWith('SELECT * FROM lahan')) return row && params[0] === 9 && params[1] === row.id_pengguna ? [{ ...row }] : [];
    if (sql.startsWith('UPDATE lahan SET')) { row.foto_lahan = params[6]; return { affectedRows: 1 }; }
    throw new Error(`Unexpected query: ${sql}`);
  };
  try {
    const bytes = Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jRZkAAAAASUVORK5CYII=', 'base64');
    const form = new FormData();
    form.set('nama_lahan', 'Sawah'); form.set('lokasi', 'Padang'); form.set('luas_lahan', '1');
    form.set('foto', new Blob([bytes], { type: 'image/png' }), 'foto.png');
    const created = await fetch(url('/api/lahan'), { method: 'POST', headers: headers(1), body: form });
    assert.equal(created.status, 201);
    assert.ok(row.foto_lahan);
    const photo = await fetch(url('/api/lahan/9/foto'), { headers: headers(1) });
    assert.equal(photo.status, 200);
    assert.deepEqual(Buffer.from(await photo.arrayBuffer()), bytes);
    assert.equal((await fetch(url('/api/lahan/9/foto'), { headers: headers(2) })).status, 404);
    const removed = await fetch(url('/api/lahan/9'), { method: 'PUT', headers: { ...headers(1), 'Content-Type': 'application/json' }, body: JSON.stringify({ hapus_foto: true }) });
    assert.equal(removed.status, 200);
    assert.equal(row.foto_lahan, null);
    assert.equal((await fetch(url('/api/lahan/9/foto'), { headers: headers(1) })).status, 404);
  } finally {
    if (row?.foto_lahan) await require('../src/services/laporanService').erase(row.foto_lahan);
    store.query = oldQuery; store.transaction = oldTransaction;
  }
});
