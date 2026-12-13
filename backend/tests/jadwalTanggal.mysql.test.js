const { test } = require('node:test');
const assert = require('node:assert/strict');

// Menggunakan tabel TEMPORARY khusus koneksi; tabel dan data pengguna tidak diubah.
test('MySQL menghitung ulang hanya jadwal otomatis belum selesai pada siklus terpilih',
  { skip: process.env.AGROPLAN_TEMP_TABLE_TEST !== '1' }, async () => {
    require('dotenv').config();
    const db = require('../src/config/db');
    const sql = require('../src/repositories/siklusQueries').updateJadwalPerawatan1;
    const conn = await db.getConnection();
    try {
      await conn.query(`CREATE TEMPORARY TABLE jadwal_perawatan (
        id_jadwal INT PRIMARY KEY, id_siklus INT NOT NULL, id_template INT NULL,
        tanggal_pelaksanaan DATE NOT NULL, hst_pengingat INT NULL,
        status_pelaksanaan VARCHAR(20) NOT NULL, tanggal_ditunda DATE NULL
      )`);
      await conn.query(`INSERT INTO jadwal_perawatan VALUES
        (1, 1, 1, '2026-01-06', 5, 'Belum', NULL),
        (2, 1, 1, '2026-01-08', 7, 'Ditunda', '2026-01-20'),
        (3, 1, 1, '2026-01-10', 9, 'Selesai', NULL),
        (4, 1, NULL, '2026-01-12', 7, 'Ditunda', '2026-01-25'),
        (5, 2, 1, '2026-01-08', 7, 'Ditunda', '2026-01-20')`);
      await conn.query(sql, ['2026-02-01', 1]);
      const [rows] = await conn.query('SELECT * FROM jadwal_perawatan ORDER BY id_jadwal');
      assert.equal(rows[0].tanggal_pelaksanaan, '2026-02-06');
      assert.equal(rows[1].tanggal_pelaksanaan, '2026-02-08');
      assert.equal(rows[1].status_pelaksanaan, 'Belum');
      assert.equal(rows[1].tanggal_ditunda, null);
      assert.equal(rows[2].tanggal_pelaksanaan, '2026-01-10');
      assert.equal(rows[2].status_pelaksanaan, 'Selesai');
      assert.equal(rows[3].tanggal_ditunda, '2026-01-25');
      assert.equal(rows[3].status_pelaksanaan, 'Ditunda');
      assert.equal(rows[4].tanggal_ditunda, '2026-01-20');
      assert.equal(rows[4].status_pelaksanaan, 'Ditunda');
    } finally {
      conn.release();
      await db.end();
    }
  });
