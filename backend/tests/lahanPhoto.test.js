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

test('foto bucket hanya dikirim kepada pemilik melalui API terproteksi', async () => {
  const storage = require('../src/services/photoStorage');
  const { GetObjectCommand } = require('@aws-sdk/client-s3');
  const oldQuery = store.query;
  const env = { PHOTO_STORAGE: 's3', S3_BUCKET: 'test', S3_ENDPOINT: 'https://storage.example.com',
    S3_REGION: 'auto', S3_ACCESS_KEY_ID: 'test', S3_SECRET_ACCESS_KEY: 'test' };
  const previous = Object.fromEntries(Object.keys(env).map(key => [key, process.env[key]]));
  Object.assign(process.env, env);
  const bytes = Buffer.from('isi-foto');
  let reads = 0;
  storage.setClientForTest({ send: async command => {
    assert.ok(command instanceof GetObjectCommand);
    reads++;
    return { Body: { transformToByteArray: async () => bytes } };
  }});
  store.query = async (_sql, params) => params[0] === 9 && params[1] === 1
    ? [{ id_lahan: 9, id_pengguna: 1, foto_lahan: `${'a'.repeat(32)}.png` }] : [];
  try {
    assert.equal((await fetch(url('/api/lahan/9/foto'), { headers: headers(2) })).status, 404);
    assert.equal(reads, 0);
    const photo = await fetch(url('/api/lahan/9/foto'), { headers: headers(1) });
    assert.equal(photo.status, 200);
    assert.match(photo.headers.get('content-type'), /^image\/png/);
    assert.deepEqual(Buffer.from(await photo.arrayBuffer()), bytes);
    assert.equal(reads, 1);
  } finally {
    storage.setClientForTest(null);
    store.query = oldQuery;
    for (const [key, value] of Object.entries(previous)) {
      if (value === undefined) delete process.env[key]; else process.env[key] = value;
    }
  }
});
