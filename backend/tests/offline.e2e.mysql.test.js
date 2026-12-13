const { test } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const os = require('node:os');

test('API offline dengan MySQL terisolasi: retry, konflik, dan kepemilikan',
  { skip: process.env.AGROPLAN_OFFLINE_E2E !== '1', timeout: 30000 }, async () => {
    if (process.env.DB_HOST !== '127.0.0.1' || !['33471', '33472'].includes(process.env.DB_PORT) || !/^agroplan_offline_e2e(?:_[0-9]+)?$/.test(process.env.DB_NAME || '')) throw Error('Instance bukan database tes terisolasi.');
    const mysql = require('mysql2/promise');
    const admin = await mysql.createConnection({ host: '127.0.0.1', port: Number(process.env.DB_PORT), user: 'root', database: process.env.DB_NAME, multipleStatements: true, dateStrings: true });
    for (const file of ['001_initial.sql', '004_offline_operations.sql']) {
      await admin.query(fs.readFileSync(path.join(__dirname, '../database/migrations', file), 'utf8'));
    }
    await admin.query("INSERT INTO pengguna (id_pengguna,nama,email,password) VALUES (1,'Satu','one@example.test','x'),(2,'Dua','two@example.test','x')");
    await admin.query("INSERT INTO lahan (id_lahan,id_pengguna,nama_lahan,lokasi,luas_lahan) VALUES (1,1,'Sawah','Padang',1)");
    await admin.query("INSERT INTO siklus_tanam (id_siklus,id_lahan,komoditas,tanggal_rencana_tanam,status_siklus) VALUES (1,1,'Padi','2026-01-01','Berjalan')");
    await admin.query("INSERT INTO jadwal_perawatan (id_jadwal,id_siklus,id_lahan,nama_kegiatan,jenis_perawatan,tanggal_pelaksanaan,status_pelaksanaan) VALUES (1,1,1,'Pupuk','Pupuk','2026-01-10','Belum')");
    process.env.JWT_SECRET = 'integration-only-012345678901234567890123456789';
    const uploadDir = fs.mkdtempSync(path.join(os.tmpdir(), 'agroplan-offline-test-'));
    process.env.AGROPLAN_UPLOAD_DIR = uploadDir;
    const jwt = require('jsonwebtoken');
    const app = require('../src/app');
    const db = require('../src/config/db');
    const server = app.listen(0, '127.0.0.1');
    await new Promise(resolve => server.once('listening', resolve));
    const token = id => jwt.sign({}, process.env.JWT_SECRET, { subject: String(id), expiresIn: '1h' });
    const base = `http://127.0.0.1:${server.address().port}/api/offline`;
    const sendReport = async (id, user = 1, withPhoto = false) => {
      const form = new FormData();
      for (const [k, v] of Object.entries({ operation_id: id, id_lahan: '1', id_siklus: '1', tanggal_lapor: '2026-01-05', jenis_kondisi: 'Hama', tingkat_keparahan: 'Rendah', catatan: 'Ringan' })) form.set(k, v);
      if (withPhoto) form.set('foto', new Blob([Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jRZkAAAAASUVORK5CYII=', 'base64')], { type: 'image/png' }), 'foto.png');
      const response = await fetch(`${base}/laporan`, { method: 'POST', headers: { Authorization: `Bearer ${token(user)}` }, body: form });
      return { status: response.status, body: await response.json() };
    };
    try {
      const operation = 'c2425d83-07c0-44f5-94fb-f1bdc6d618b0';
      const [a, b] = await Promise.all([sendReport(operation, 1, true), sendReport(operation, 1, true)]);
      assert.equal(a.status, 201); assert.equal(b.status, 201);
      assert.equal(a.body.data.id_laporan, b.body.data.id_laporan);
      const [counts] = await admin.query('SELECT COUNT(*) AS n FROM laporan_kondisi');
      assert.equal(counts[0].n, 1);
      const photo = await fetch(`http://127.0.0.1:${server.address().port}/api/laporan/${a.body.data.id_laporan}/foto`, { headers: { Authorization: `Bearer ${token(1)}` } });
      assert.equal(photo.status, 200);
      const otherPhoto = await fetch(`http://127.0.0.1:${server.address().port}/api/laporan/${a.body.data.id_laporan}/foto`, { headers: { Authorization: `Bearer ${token(2)}` } });
      assert.equal(otherPhoto.status, 404);
      assert.equal(fs.readdirSync(uploadDir).length, 1);
      assert.equal((await sendReport('aee21aa9-71a6-4ef4-a8b8-8154c6f35157', 2)).status, 409);
      const payload = { operation_id: '14bbc9d0-d941-44aa-8e19-3950afb35b80', id_jadwal: 1,
        sebelum: { status_pelaksanaan: 'Belum', tanggal_pelaksanaan: '2026-01-10', tanggal_ditunda: null },
        perubahan: { status_pelaksanaan: 'Selesai', tanggal_ditunda: null } };
      const sendStatus = async body => { const response = await fetch(`${base}/jadwal/status`, { method: 'POST', headers: { Authorization: `Bearer ${token(1)}`, 'Content-Type': 'application/json' }, body: JSON.stringify(body) }); return response.status; };
      assert.equal(await sendStatus(payload), 200);
      assert.equal(await sendStatus(payload), 200);
      assert.equal(await sendStatus({ ...payload, operation_id: '44a85626-d486-4c10-9edc-822ddf3b84f6' }), 409);
    } finally {
      await new Promise(resolve => server.close(resolve)); await db.end(); await admin.end();
      fs.rmSync(uploadDir, { recursive: true, force: true });
    }
  });
