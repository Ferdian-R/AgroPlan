const { test } = require('node:test');
const assert = require('node:assert/strict');

test('edit offline atomik, aman diulang, dan mendeteksi konflik di MySQL',
  { skip: process.env.AGROPLAN_TEMP_TABLE_TEST !== '1' }, async () => {
    const db = require('../src/config/db');
    const connection = await db.getConnection();
    const { createOfflineLahanService } = require('../src/services/offlineLahanService');
    const repository = {
      query: async (sql, params, c) => (await c.query(sql, params))[0],
      transaction: async (fn) => {
        await connection.beginTransaction();
        try { const result = await fn(connection); await connection.commit(); return result; }
        catch (err) { await connection.rollback(); throw err; }
      },
    };
    try {
      await connection.query('CREATE TEMPORARY TABLE lahan (id_lahan INT PRIMARY KEY, id_pengguna INT NOT NULL, nama_lahan VARCHAR(100), lokasi VARCHAR(200), luas_lahan DECIMAL(8,2))');
      await connection.query('CREATE TEMPORARY TABLE offline_operations (id_pengguna INT NOT NULL, operation_id CHAR(36) NOT NULL, payload_hash CHAR(64) NOT NULL, result_json JSON NULL, PRIMARY KEY (id_pengguna, operation_id))');
      await connection.query("INSERT INTO lahan VALUES (1,1,'Awal','Padang',1.00), (2,2,'Milik orang lain','Padang',1.00)");
      const edit = createOfflineLahanService(repository);
      const body = { operation_id: 'c2425d83-07c0-44f5-94fb-f1bdc6d618b0', id_lahan: 1,
        sebelum: { nama_lahan: 'Awal', lokasi: 'Padang', luas_lahan: 1 },
        perubahan: { nama_lahan: 'Baru', lokasi: 'Solok', luas_lahan: 2 } };
      const first = await edit(1, body);
      assert.equal(first.nama_lahan, 'Baru');
      assert.deepEqual(await edit(1, body), first);
      await assert.rejects(edit(1, { ...body, perubahan: { ...body.perubahan, nama_lahan: 'Berbeda' } }), e => e.status === 409 && e.errorCode === 'OPERATION_ID_REUSED');
      await assert.rejects(edit(1, { ...body, operation_id: '0e568768-8a98-4f3e-b719-fafc53b4e819' }), e => e.status === 409 && e.errorCode === 'OFFLINE_CONFLICT');
      await assert.rejects(edit(1, { ...body, id_lahan: 2, operation_id: '25d817cb-c39c-4424-8296-1e74d26e0e63' }), e => e.status === 409 && e.errorCode === 'OFFLINE_CONFLICT');
      const [other] = await connection.query('SELECT nama_lahan FROM lahan WHERE id_lahan=2');
      assert.equal(other[0].nama_lahan, 'Milik orang lain');
      const [operations] = await connection.query('SELECT COUNT(*) AS jumlah FROM offline_operations');
      assert.equal(operations[0].jumlah, 1);
    } finally {
      connection.release();
      await db.end();
    }
  });
