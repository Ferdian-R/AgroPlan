const { test, after } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs/promises');
const os = require('node:os');
const path = require('node:path');

const db = require('../src/config/db');
const { verifySchedulerAccess } = require('../src/controllers/notifikasiController');
const { reconcileOrphanPhotos } = require('../scripts/cleanup-orphan-photos');
const { createOfflineLahanCreateService } = require('../src/services/offlineLahanService');
const { createOfflineSiklusService } = require('../src/services/offlineSiklusService');
const { createOfflinePanenService } = require('../src/services/offlinePanenService');

after(() => db.end());

test('verifySchedulerAccess menolak request tanpa X-Scheduler-Secret saat secret atau mode production aktif', () => {
  const prevSecret = process.env.SCHEDULER_SECRET;
  const prevEnv = process.env.NODE_ENV;
  try {
    process.env.SCHEDULER_SECRET = 'rahasia-admin-123';
    process.env.NODE_ENV = 'development';

    assert.throws(
      () => verifySchedulerAccess({ get: () => '' }),
      (e) => e.status === 403
    );
    assert.throws(
      () => verifySchedulerAccess({ get: () => 'salah' }),
      (e) => e.status === 403
    );
    assert.doesNotThrow(() =>
      verifySchedulerAccess({
        get: (h) => (h === 'X-Scheduler-Secret' ? 'rahasia-admin-123' : ''),
      })
    );

    delete process.env.SCHEDULER_SECRET;
    process.env.NODE_ENV = 'production';
    assert.throws(
      () => verifySchedulerAccess({ get: () => '' }),
      (e) => e.status === 403
    );
  } finally {
    if (prevSecret === undefined) delete process.env.SCHEDULER_SECRET;
    else process.env.SCHEDULER_SECRET = prevSecret;
    if (prevEnv === undefined) delete process.env.NODE_ENV;
    else process.env.NODE_ENV = prevEnv;
  }
});

test('reconcileOrphanPhotos mempertahankan foto aktif/baru dan hanya menghapus foto yatim lama', async () => {
  const tmpDir = await fs.mkdtemp(path.join(os.tmpdir(), 'agroplan-orphan-'));
  try {
    const referencedFile = '11111111111111111111111111111111.jpg';
    const orphanOldFile = '22222222222222222222222222222222.png';
    const orphanRecentFile = '33333333333333333333333333333333.webp';

    for (const f of [referencedFile, orphanOldFile, orphanRecentFile]) {
      await fs.writeFile(path.join(tmpDir, f), Buffer.from('img'));
    }
    const now = Date.now();
    const oldTime = new Date(now - 60 * 60 * 1000);
    await fs.utimes(path.join(tmpDir, orphanOldFile), oldTime, oldTime);
    await fs.utimes(path.join(tmpDir, referencedFile), oldTime, oldTime);

    const queryFn = async (sql) => {
      if (sql.includes('FROM lahan')) return [{ foto_lahan: referencedFile }];
      if (sql.includes('FROM laporan_kondisi')) return [];
      if (sql.includes('FROM offline_operations')) return [];
      return [];
    };

    const dry = await reconcileOrphanPhotos({ queryFn, uploadDir: tmpDir, apply: false, now });
    assert.equal(dry.orphansFound, 1);
    assert.equal(dry.deleted, 0);
    assert.equal(dry.skippedRecent, 1);
    assert.deepEqual(dry.files, [orphanOldFile]);

    const applied = await reconcileOrphanPhotos({ queryFn, uploadDir: tmpDir, apply: true, now });
    assert.equal(applied.deleted, 1);
    await assert.rejects(fs.access(path.join(tmpDir, orphanOldFile)));
    await fs.access(path.join(tmpDir, referencedFile));
    await fs.access(path.join(tmpDir, orphanRecentFile));
  } finally {
    await fs.rm(tmpDir, { recursive: true, force: true });
  }
});

test('offline tambah lahan, siklus baru, dan panen baru bersifat idempoten terhadap retry operation_id', async () => {
  const ops = new Map();
  let photoSeq = 0;
  const erased = [];

  const repository = {
    transaction: async (fn) => fn({}),
    query: async (sql, params) => {
      if (sql.startsWith('INSERT INTO offline_operations')) {
        const key = `${params[0]}:${params[1]}`;
        if (!ops.has(key)) ops.set(key, { payload_hash: params[2], result_json: null });
        return {};
      }
      if (sql.startsWith('SELECT payload_hash')) {
        return [...ops.values()].slice(-1);
      }
      if (sql.startsWith('UPDATE offline_operations')) {
        const key = `${params[1]}:${params[2]}`;
        ops.get(key).result_json = params[0];
        return {};
      }
      if (sql.startsWith('INSERT INTO lahan')) return { insertId: 77 };
      if (sql.startsWith('SELECT * FROM lahan WHERE id_lahan=? AND id_pengguna=? FOR UPDATE')) {
        return [{ id_lahan: params[0], nama_lahan: 'Sawah Baru' }];
      }
      if (sql.startsWith('SELECT * FROM lahan')) {
        return [{ id_lahan: 77, nama_lahan: 'Sawah Baru', foto_lahan: 'f1.jpg' }];
      }
      if (sql.startsWith('SELECT * FROM referensi_komoditas')) {
        return [{ id_komoditas: 1, nama_komoditas: 'Padi' }];
      }
      if (sql.startsWith('INSERT INTO siklus_tanam')) return { insertId: 88 };
      if (sql.startsWith('INSERT INTO jadwal_perawatan')) return {};
      if (sql.startsWith('SELECT s.*,l.nama_lahan,l.luas_lahan FROM siklus_tanam')) {
        return [{ id_siklus: 88, id_lahan: 77, komoditas: 'Padi', status_siklus: 'Berjalan' }];
      }
      if (sql.includes('produktivitas_referensi')) {
        return [{
          id_siklus: 88,
          id_lahan: 77,
          nama_lahan: 'Sawah Baru',
          komoditas: 'Padi',
          luas_lahan: 2,
          tanggal_rencana_tanam: '2026-01-01',
          tanggal_tanam_aktual: '2026-01-01',
          status_siklus: 'Berjalan',
          produktivitas_referensi: 5.5,
        }];
      }
      if (sql.startsWith('INSERT INTO riwayat_panen')) return { insertId: 99 };
      if (sql.startsWith('UPDATE siklus_tanam')) return {};
      throw new Error(`Query tidak terduga: ${sql}`);
    },
  };

  const photoStore = {
    savePhoto: async (f) => (f ? `f${++photoSeq}.jpg` : null),
    erase: async (p) => erased.push(p),
  };

  const createLahan = createOfflineLahanCreateService(repository, photoStore);
  const lahanOp = '11111111-1111-4111-8111-111111111111';
  const file = { buffer: Buffer.from('jpeg-data') };
  const l1 = await createLahan(1, { operation_id: lahanOp, nama_lahan: 'Sawah Baru', lokasi: 'Sleman', luas_lahan: 2 }, file);
  const l2 = await createLahan(1, { operation_id: lahanOp, nama_lahan: 'Sawah Baru', lokasi: 'Sleman', luas_lahan: 2 }, file);
  assert.deepEqual(l1, l2);
  assert.deepEqual(erased, ['f2.jpg']);

  const createSiklus = createOfflineSiklusService(repository);
  const siklusOp = '22222222-2222-4222-8222-222222222222';
  const s1 = await createSiklus(1, { operation_id: siklusOp, id_lahan: 77, komoditas: 'Padi', tanggal_rencana_tanam: '2026-01-01' });
  assert.equal(s1.id_siklus, 88);

  const createPanen = createOfflinePanenService(repository);
  const panenOp = '33333333-3333-4333-8333-333333333333';
  const p1 = await createPanen(1, { operation_id: panenOp, id_siklus: 88, id_lahan: 77, tanggal_panen: '2026-04-15', jumlah_hasil_ton: 11.2 });
  assert.equal(p1.id_panen, 99);
  assert.equal(p1.estimasi_hasil_ton, 11);
});
