const { test } = require('node:test');
const assert = require('node:assert/strict');

test('dua request bersamaan dengan ID operasi sama hanya diterapkan sekali',
  { skip: process.env.AGROPLAN_ISOLATED_OFFLINE_TEST !== '1' }, async () => {
    if (process.env.DB_HOST !== '127.0.0.1' || process.env.DB_PORT !== '33471' ||
        process.env.DB_NAME !== 'agroplan_isolated_test') {
      throw new Error('Tes hanya boleh menggunakan instance MySQL terisolasi khusus pada port 33471.');
    }
    const store = require('../src/repositories/store');
    const { editLahan } = require('../src/services/offlineLahanService');
    try {
      await store.query('CREATE TABLE lahan (id_lahan INT PRIMARY KEY, id_pengguna INT NOT NULL, nama_lahan VARCHAR(100), lokasi VARCHAR(200), luas_lahan DECIMAL(8,2)) ENGINE=InnoDB');
      await store.query('CREATE TABLE offline_operations (id_pengguna INT NOT NULL, operation_id CHAR(36) NOT NULL, payload_hash CHAR(64) NOT NULL, result_json JSON NULL, PRIMARY KEY (id_pengguna, operation_id)) ENGINE=InnoDB');
      await store.query("INSERT INTO lahan VALUES (1,1,'Awal','Padang',1.00)");
      const body = { operation_id: 'c2425d83-07c0-44f5-94fb-f1bdc6d618b0', id_lahan: 1,
        sebelum: { nama_lahan: 'Awal', lokasi: 'Padang', luas_lahan: 1 },
        perubahan: { nama_lahan: 'Baru', lokasi: 'Solok', luas_lahan: 2 } };
      const results = await Promise.all([editLahan(1, body), editLahan(1, body)]);
      assert.deepEqual(results[0], results[1]);
      assert.equal(results[0].nama_lahan, 'Baru');
      const [count] = await store.query('SELECT COUNT(*) AS jumlah FROM offline_operations');
      assert.equal(count.jumlah, 1);
    } finally {
      await store.db.end();
    }
  });
