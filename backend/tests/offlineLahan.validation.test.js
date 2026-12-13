const { test, after } = require('node:test');
const assert = require('node:assert/strict');
const { editLahan } = require('../src/services/offlineLahanService');
const db = require('../src/config/db');

after(() => db.end());

test('operasi offline menolak request kosong dan UUID tidak valid', async () => {
  await assert.rejects(editLahan(1, undefined), error => error.status === 400);
  await assert.rejects(editLahan(1, { operation_id: 'tidak-valid' }), error => error.status === 400);
  await assert.rejects(editLahan(1, { operation_id: 'c2425d83-07c0-44f5-94fb-f1bdc6d618b0', id_lahan: 1 }), error => error.status === 400);
});
