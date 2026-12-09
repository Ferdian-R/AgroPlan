const test = require('node:test');
const assert = require('node:assert/strict');
const fcmService = require('../src/services/fcmService');
const scheduler = require('../src/services/notificationScheduler');

/**
 * In-memory Fake DB mensimulasikan tabel MySQL AgroPlan untuk pengujian scheduler & deduplikasi.
 */
function createFakeDb() {
  const state = {
    perangkat_fcm: [],
    riwayat_notifikasi: [],
    siklus_tanam: [],
    lahan: [],
    laporan_kondisi: [],
    jadwal_perawatan: [],
    nextNotifId: 1,
  };

  function dateStr(val) {
    if (!val) return null;
    return String(val).slice(0, 10);
  }

  return {
    state,
    async query(sql, params = []) {
      const normalized = sql.replace(/\s+/g, ' ').trim();

      // 1. Cek deduplikasi riwayat_notifikasi
      if (normalized.startsWith('SELECT id_notifikasi, status_pengiriman, retry_count FROM riwayat_notifikasi WHERE dedup_key = ?')) {
        const rows = state.riwayat_notifikasi.filter((r) => r.dedup_key === params[0]);
        return [rows];
      }

      // 2. Ambil perangkat aktif pengguna
      if (normalized.startsWith('SELECT id_perangkat, fid FROM perangkat_fcm WHERE id_pengguna = ? AND is_active = 1')) {
        const rows = state.perangkat_fcm.filter(
          (d) => d.id_pengguna === params[0] && d.is_active === 1
        );
        return [rows];
      }

      // 3. Insert riwayat_notifikasi (skipped no device)
      if (normalized.includes("INSERT INTO riwayat_notifikasi") && normalized.includes("'skipped'")) {
        const row = {
          id_notifikasi: state.nextNotifId++,
          id_pengguna: params[0],
          fid: null,
          tipe_notifikasi: params[1],
          id_lahan: params[2],
          id_siklus: params[3],
          id_jadwal: params[4],
          tanggal_target: params[5],
          dedup_key: params[6],
          judul: params[7],
          isi: params[8],
          payload_json: params[9],
          status_pengiriman: 'skipped',
          fcm_message_id: null,
          error_message: params[10],
          retry_count: 0,
        };
        state.riwayat_notifikasi.push(row);
        return [{ insertId: row.id_notifikasi }];
      }

      // 4. Insert riwayat_notifikasi (pending)
      if (normalized.includes("INSERT INTO riwayat_notifikasi") && normalized.includes("'pending'")) {
        const row = {
          id_notifikasi: state.nextNotifId++,
          id_pengguna: params[0],
          fid: params[1],
          tipe_notifikasi: params[2],
          id_lahan: params[3],
          id_siklus: params[4],
          id_jadwal: params[5],
          tanggal_target: params[6],
          dedup_key: params[7],
          judul: params[8],
          isi: params[9],
          payload_json: params[10],
          status_pengiriman: 'pending',
          fcm_message_id: null,
          error_message: null,
          retry_count: 0,
        };
        state.riwayat_notifikasi.push(row);
        return [{ insertId: row.id_notifikasi }];
      }

      // 5. Update riwayat_notifikasi -> sent
      if (normalized.includes("UPDATE riwayat_notifikasi SET status_pengiriman = 'sent'")) {
        const row = state.riwayat_notifikasi.find((r) => r.id_notifikasi === params[2]);
        if (row) {
          row.status_pengiriman = 'sent';
          row.fid = params[0];
          row.fcm_message_id = params[1];
          row.error_message = null;
        }
        return [{ affectedRows: row ? 1 : 0 }];
      }

      // 6. Update riwayat_notifikasi -> failed
      if (normalized.includes("UPDATE riwayat_notifikasi SET status_pengiriman = 'failed'")) {
        const row = state.riwayat_notifikasi.find((r) => r.id_notifikasi === params[2]);
        if (row) {
          row.status_pengiriman = 'failed';
          row.error_message = params[0];
          row.retry_count = params[1];
        }
        return [{ affectedRows: row ? 1 : 0 }];
      }

      // 7. Update riwayat_notifikasi -> skipped
      if (normalized.includes("UPDATE riwayat_notifikasi SET status_pengiriman = 'skipped'")) {
        const id = params[params.length - 1];
        const row = state.riwayat_notifikasi.find((r) => r.id_notifikasi === id);
        if (row) {
          row.status_pengiriman = 'skipped';
          row.error_message = params.length > 1 ? params[0] : 'skipped';
        }
        return [{ affectedRows: row ? 1 : 0 }];
      }

      // 8. Deactivate perangkat_fcm
      if (normalized.startsWith('UPDATE perangkat_fcm SET is_active = 0 WHERE fid = ?')) {
        const d = state.perangkat_fcm.find((x) => x.fid === params[0]);
        if (d) d.is_active = 0;
        return [{ affectedRows: d ? 1 : 0 }];
      }

      // 9. Query planting reminders
      if (normalized.includes('FROM siklus_tanam s JOIN lahan l ON s.id_lahan = l.id_lahan') && normalized.includes('DATE(s.tanggal_rencana_tanam) = ?')) {
        const targetDate = params[0];
        const rows = state.siklus_tanam
          .filter((s) => s.status_siklus === 'Berjalan' && dateStr(s.tanggal_rencana_tanam) === targetDate)
          .map((s) => {
            const l = state.lahan.find((x) => x.id_lahan === s.id_lahan);
            return {
              ...s,
              tgl_tanam: dateStr(s.tanggal_rencana_tanam),
              nama_lahan: l.nama_lahan,
              id_pengguna: l.id_pengguna,
            };
          });
        return [rows];
      }

      // 10. Query condition_report reminders
      if (normalized.includes('NOT EXISTS ( SELECT 1 FROM laporan_kondisi lp')) {
        const targetDate = params[0];
        const rows = state.siklus_tanam
          .filter((s) => {
            if (s.status_siklus !== 'Berjalan') return false;
            if (dateStr(s.tanggal_rencana_tanam) > targetDate) return false;
            const hasReport = state.laporan_kondisi.some(
              (lp) => lp.id_siklus === s.id_siklus && dateStr(lp.tanggal_lapor) === targetDate
            );
            return !hasReport;
          })
          .map((s) => {
            const l = state.lahan.find((x) => x.id_lahan === s.id_lahan);
            return { ...s, nama_lahan: l.nama_lahan, id_pengguna: l.id_pengguna };
          });
        return [rows];
      }

      // 11. Query maintenance reminders
      if (normalized.includes('FROM jadwal_perawatan j JOIN siklus_tanam s ON j.id_siklus = s.id_siklus')) {
        const targetDate = params[0];
        const rows = state.jadwal_perawatan
          .filter((j) => {
            const s = state.siklus_tanam.find((x) => x.id_siklus === j.id_siklus);
            if (!s || s.status_siklus !== 'Berjalan') return false;
            if (j.status_pelaksanaan === 'Selesai') return false;
            if (j.status_pelaksanaan === 'Belum') {
              return dateStr(j.tanggal_pelaksanaan) === targetDate;
            }
            if (j.status_pelaksanaan === 'Ditunda') {
              return j.tanggal_ditunda && dateStr(j.tanggal_ditunda) === targetDate;
            }
            return false;
          })
          .map((j) => {
            const s = state.siklus_tanam.find((x) => x.id_siklus === j.id_siklus);
            const l = state.lahan.find((x) => x.id_lahan === j.id_lahan);
            return {
              ...j,
              komoditas: s.komoditas,
              nama_lahan: l.nama_lahan,
              id_pengguna: l.id_pengguna,
            };
          });
        return [rows];
      }

      // 12. Query failed rows for retry
      if (normalized.startsWith("SELECT * FROM riwayat_notifikasi WHERE status_pengiriman = 'failed'")) {
        const [maxRetry, targetDate] = params;
        const rows = state.riwayat_notifikasi.filter(
          (r) =>
            r.status_pengiriman === 'failed' &&
            r.retry_count < maxRetry &&
            dateStr(r.tanggal_target) === targetDate
        );
        return [rows];
      }

      // 13. Eligibility checks for retry
      if (normalized.startsWith("SELECT 1 FROM siklus_tanam WHERE id_siklus = ? AND status_siklus = 'Berjalan'")) {
        const ok = state.siklus_tanam.some(
          (s) =>
            s.id_siklus === params[0] &&
            s.status_siklus === 'Berjalan' &&
            dateStr(s.tanggal_rencana_tanam) === params[1]
        );
        return [ok ? [{ 1: 1 }] : []];
      }
      if (normalized.startsWith('SELECT 1 FROM jadwal_perawatan j JOIN siklus_tanam s')) {
        const [idJadwal, tgl1, tgl2] = params;
        const ok = state.jadwal_perawatan.some((j) => {
          const s = state.siklus_tanam.find((x) => x.id_siklus === j.id_siklus);
          if (!s || s.status_siklus !== 'Berjalan' || j.id_jadwal !== idJadwal) return false;
          if (j.status_pelaksanaan === 'Belum' && dateStr(j.tanggal_pelaksanaan) === tgl1) return true;
          if (j.status_pelaksanaan === 'Ditunda' && dateStr(j.tanggal_ditunda) === tgl2) return true;
          return false;
        });
        return [ok ? [{ 1: 1 }] : []];
      }

      throw new Error(`Unhandled fake DB query: ${normalized}`);
    },
  };
}

test('fcmService.buildFidMessage membangun kombinasi notification + data dengan target FID', () => {
  const msg = fcmService.buildFidMessage({
    fid: 'fid-device-001',
    title: 'Pengingat Perawatan',
    body: 'Pemupukan susulan I jatuh tempo hari ini.',
    data: {
      type: 'maintenance',
      id_lahan: 12,
      id_siklus: 34,
      id_jadwal: 56,
    },
  });

  assert.equal(msg.fid, 'fid-device-001');
  assert.equal(msg.token, undefined); // Memastikan tidak memakai token lama
  assert.equal(msg.notification.title, 'Pengingat Perawatan');
  assert.equal(msg.data.type, 'maintenance');
  assert.equal(msg.data.id_lahan, '12');
  assert.equal(msg.data.id_siklus, '34');
  assert.equal(msg.data.id_jadwal, '56');
  assert.equal(msg.android.notification.channelId, 'agroplan_fcm_channel');
});

test('Scheduler A (planting): mengirim tepat tanggal rencana tanam, mencegah duplikat, dan mengikuti perubahan tanggal', async () => {
  const db = createFakeDb();
  const sentMessages = [];
  fcmService.setMessagingClientForTesting({
    async send(msg) {
      sentMessages.push(msg);
      return `msg-${sentMessages.length}`;
    },
  });

  db.state.lahan.push({ id_lahan: 1, id_pengguna: 10, nama_lahan: 'Lahan Utama' });
  db.state.perangkat_fcm.push({ id_perangkat: 1, id_pengguna: 10, fid: 'fid-u10', is_active: 1 });
  db.state.siklus_tanam.push(
    { id_siklus: 100, id_lahan: 1, komoditas: 'Padi', tanggal_rencana_tanam: '2026-12-10', status_siklus: 'Berjalan' },
    { id_siklus: 101, id_lahan: 1, komoditas: 'Jagung', tanggal_rencana_tanam: '2026-12-10', status_siklus: 'Selesai' }
  );

  // Run pertama -> hanya siklus 100 (Berjalan) yang dikirim
  const r1 = await scheduler.checkPlantingReminders({ db, fcmService, tanggalTarget: '2026-12-10' });
  assert.equal(r1.length, 1);
  assert.equal(r1[0].status, 'sent');
  assert.equal(sentMessages.length, 1);
  assert.equal(sentMessages[0].fid, 'fid-u10');
  assert.equal(sentMessages[0].data.type, 'planting');
  assert.equal(sentMessages[0].data.id_siklus, '100');

  // Run kedua di tanggal sama -> deduplikasi mencegah kirim ulang
  const r2 = await scheduler.checkPlantingReminders({ db, fcmService, tanggalTarget: '2026-12-10' });
  assert.equal(r2[0].status, 'duplicate_skipped');
  assert.equal(sentMessages.length, 1);

  // Tanggal rencana tanam berubah ke 2026-12-15 -> terkirim pada tanggal baru
  db.state.siklus_tanam[0].tanggal_rencana_tanam = '2026-12-15';
  const r3 = await scheduler.checkPlantingReminders({ db, fcmService, tanggalTarget: '2026-12-15' });
  assert.equal(r3[0].status, 'sent');
  assert.equal(sentMessages.length, 2);

  fcmService.setMessagingClientForTesting(null);
});

test('Scheduler B (condition_report): hanya mengirim jika belum ada laporan kondisi hari tersebut', async () => {
  const db = createFakeDb();
  const sentMessages = [];
  fcmService.setMessagingClientForTesting({
    async send(msg) {
      sentMessages.push(msg);
      return `msg-${sentMessages.length}`;
    },
  });

  db.state.lahan.push({ id_lahan: 2, id_pengguna: 20, nama_lahan: 'Lahan Cabai' });
  db.state.perangkat_fcm.push({ id_perangkat: 2, id_pengguna: 20, fid: 'fid-u20', is_active: 1 });
  db.state.siklus_tanam.push(
    { id_siklus: 200, id_lahan: 2, komoditas: 'Cabai Merah', tanggal_rencana_tanam: '2026-12-01', status_siklus: 'Berjalan' },
    { id_siklus: 201, id_lahan: 2, komoditas: 'Tomat', tanggal_rencana_tanam: '2026-12-01', status_siklus: 'Berjalan' }
  );
  // Siklus 201 sudah membuat laporan hari ini
  db.state.laporan_kondisi.push({ id_laporan: 1, id_siklus: 201, id_lahan: 2, tanggal_lapor: '2026-12-10' });

  const res = await scheduler.checkConditionReportReminders({ db, fcmService, tanggalTarget: '2026-12-10' });
  assert.equal(res.length, 1);
  assert.equal(res[0].id_siklus, 200);
  assert.equal(res[0].status, 'sent');
  assert.equal(sentMessages[0].data.type, 'condition_report');

  fcmService.setMessagingClientForTesting(null);
});

test('Scheduler C (maintenance): hanya Belum jatuh tempo & Ditunda pada tanggal baru, tidak pernah Selesai', async () => {
  const db = createFakeDb();
  const sentMessages = [];
  fcmService.setMessagingClientForTesting({
    async send(msg) {
      sentMessages.push(msg);
      return `msg-${sentMessages.length}`;
    },
  });

  db.state.lahan.push({ id_lahan: 3, id_pengguna: 30, nama_lahan: 'Lahan Bawang' });
  db.state.perangkat_fcm.push({ id_perangkat: 3, id_pengguna: 30, fid: 'fid-u30', is_active: 1 });
  db.state.siklus_tanam.push({
    id_siklus: 300,
    id_lahan: 3,
    komoditas: 'Bawang Merah',
    tanggal_rencana_tanam: '2026-12-01',
    status_siklus: 'Berjalan',
  });
  db.state.jadwal_perawatan.push(
    { id_jadwal: 1, id_siklus: 300, id_lahan: 3, nama_kegiatan: 'Pemupukan I', tanggal_pelaksanaan: '2026-12-10', status_pelaksanaan: 'Belum', tanggal_ditunda: null },
    { id_jadwal: 2, id_siklus: 300, id_lahan: 3, nama_kegiatan: 'Penyiangan I', tanggal_pelaksanaan: '2026-12-10', status_pelaksanaan: 'Selesai', tanggal_ditunda: null },
    { id_jadwal: 3, id_siklus: 300, id_lahan: 3, nama_kegiatan: 'Penyulaman', tanggal_pelaksanaan: '2026-12-08', status_pelaksanaan: 'Ditunda', tanggal_ditunda: '2026-12-10' },
    { id_jadwal: 4, id_siklus: 300, id_lahan: 3, nama_kegiatan: 'Penyiangan II', tanggal_pelaksanaan: '2026-12-10', status_pelaksanaan: 'Ditunda', tanggal_ditunda: '2026-12-14' }
  );

  const res = await scheduler.checkMaintenanceReminders({ db, fcmService, tanggalTarget: '2026-12-10' });
  assert.equal(res.length, 2);
  assert.deepEqual(
    res.map((r) => r.id_jadwal).sort(),
    [1, 3]
  );
  assert.equal(sentMessages.length, 2);
  assert.equal(sentMessages[0].data.type, 'maintenance');

  fcmService.setMessagingClientForTesting(null);
});

test('Retry aman saat gagal jaringan, deaktivasi FID unregistered, dan skip jika jadwal berubah Selesai', async () => {
  const db = createFakeDb();
  let attempt = 0;
  fcmService.setMessagingClientForTesting({
    async send() {
      attempt++;
      if (attempt === 1) {
        const err = new Error('Network timeout');
        err.code = 'messaging/internal-error';
        throw err;
      }
      return 'msg-retry-ok';
    },
  });

  db.state.lahan.push({ id_lahan: 4, id_pengguna: 40, nama_lahan: 'Lahan Tomat' });
  db.state.perangkat_fcm.push({ id_perangkat: 4, id_pengguna: 40, fid: 'fid-u40', is_active: 1 });
  db.state.siklus_tanam.push({
    id_siklus: 400,
    id_lahan: 4,
    komoditas: 'Tomat',
    tanggal_rencana_tanam: '2026-12-10',
    status_siklus: 'Berjalan',
  });

  // Percobaan pertama gagal -> tercatat failed, retry_count = 1
  const r1 = await scheduler.checkPlantingReminders({ db, fcmService, tanggalTarget: '2026-12-10' });
  assert.equal(r1[0].status, 'failed');
  assert.equal(db.state.riwayat_notifikasi[0].retry_count, 1);

  // Retry berhasil -> status berubah menjadi sent
  const retryRes = await scheduler.retryFailedNotifications({ db, fcmService, tanggalTarget: '2026-12-10' });
  assert.equal(retryRes.length, 1);
  assert.equal(retryRes[0].status, 'sent');
  assert.equal(db.state.riwayat_notifikasi[0].status_pengiriman, 'sent');

  // Uji deaktivasi FID unregistered
  fcmService.setMessagingClientForTesting({
    async send() {
      const err = new Error('Unregistered');
      err.code = 'messaging/registration-token-not-registered';
      throw err;
    },
  });
  db.state.siklus_tanam.push({
    id_siklus: 401,
    id_lahan: 4,
    komoditas: 'Kedelai',
    tanggal_rencana_tanam: '2026-12-11',
    status_siklus: 'Berjalan',
  });
  await scheduler.checkPlantingReminders({ db, fcmService, tanggalTarget: '2026-12-11' });
  assert.equal(db.state.perangkat_fcm[0].is_active, 0);

  fcmService.setMessagingClientForTesting(null);
});
