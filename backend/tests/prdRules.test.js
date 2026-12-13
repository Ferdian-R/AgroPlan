const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('fs');
const path = require('path');
const siklusQueries = require('../src/repositories/siklusQueries');

test('Seed 001_referensi.sql berisi 6 komoditas resmi & 36 template jadwal sesuai PRD Tabel 2.5.3', () => {
  const sql = fs.readFileSync(
    path.join(__dirname, '../database/seeds/001_referensi.sql'),
    'utf8'
  );

  for (const komoditas of ['Padi', 'Jagung', 'Kedelai', 'Cabai Merah', 'Bawang Merah', 'Tomat']) {
    assert.ok(sql.includes(`'${komoditas}'`), `Komoditas ${komoditas} wajib ada di seed`);
  }

  const templateInserts = sql
    .split(/\r?\n/)
    .filter((line) => line.trim().startsWith('INSERT INTO template_jadwal'));
  assert.equal(templateInserts.length, 36, 'Jumlah template jadwal PRD Tabel 2.5.3 harus tepat 36');

  // Spot-check poin penting PRD 2.5.3
  assert.ok(sql.includes("Pemupukan susulan III (bila diperlukan)"), 'Padi harus punya Pemupukan susulan III');
  assert.ok(sql.includes(",135,'S4'"), 'Padi mulai periksa kesiapan panen harus 135 HST');
  assert.ok(sql.includes("'Pemasangan ajir','Segera setelah tanam',1,'S17'"), 'Tomat pemasangan ajir harus 1 HST');
  assert.ok(sql.includes('Pemupukan susulan lanjutan (60 HST)'), 'Tomat harus punya pemupukan lanjutan 40, 50, 60 HST');

  // Pastikan setiap rentang_hst aman untuk VARCHAR(50) pada skema yang sudah ada
  for (const line of templateInserts) {
    const match = line.match(/,'([^']+)',\d+,'[^']+' WHERE NOT EXISTS/);
    assert.ok(match, `Format baris template harus valid: ${line}`);
    assert.ok(
      match[1].length <= 50,
      `rentang_hst terlalu panjang (${match[1].length} > 50): ${match[1]}`
    );
  }
});

test('Perubahan tanggal menghitung ulang Belum dan Ditunda, tetapi tidak menyentuh jadwal selesai atau manual', () => {
  const q = siklusQueries.updateJadwalPerawatan1;
  assert.match(q, /status_pelaksanaan='Belum'/i);
  assert.match(q, /IN\s*\('Belum','Ditunda'\)/i);
  assert.match(q, /tanggal_ditunda=NULL/i);
  assert.match(q, /hst_pengingat IS NOT NULL/i);
  assert.match(q, /id_template IS NOT NULL/i);
  assert.match(q, /id_siklus=\?/i);
});
