const cron = require('node-cron');
const defaultDb = require('../config/db');
const defaultFcmService = require('./fcmService');

const JAKARTA_TIMEZONE = 'Asia/Jakarta';
const MAX_RETRY = parseInt(process.env.FCM_MAX_RETRY || '3', 10);

const _cronTasks = [];

/**
 * Mengembalikan tanggal hari ini dalam format YYYY-MM-DD sesuai zona waktu Asia/Jakarta.
 */
function getJakartaDateString(date = new Date()) {
  const formatter = new Intl.DateTimeFormat('en-CA', {
    timeZone: JAKARTA_TIMEZONE,
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
  });
  return formatter.format(date);
}

/**
 * Memastikan tabel FCM tersedia (aman dipanggil saat startup maupun test).
 */
async function ensureNotificationTables(db = defaultDb) {
  await db.query(`
    CREATE TABLE IF NOT EXISTS perangkat_fcm (
      id_perangkat INT AUTO_INCREMENT PRIMARY KEY,
      id_pengguna INT NOT NULL,
      fid VARCHAR(255) NOT NULL UNIQUE,
      platform VARCHAR(30) DEFAULT 'android',
      app_version VARCHAR(30) NULL,
      is_active TINYINT(1) DEFAULT 1,
      last_seen_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
      tanggal_dibuat TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
      tanggal_diubah TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
      INDEX idx_perangkat_pengguna_aktif (id_pengguna, is_active),
      FOREIGN KEY (id_pengguna) REFERENCES pengguna(id_pengguna) ON DELETE CASCADE
    ) ENGINE=InnoDB
  `);

  await db.query(`
    CREATE TABLE IF NOT EXISTS riwayat_notifikasi (
      id_notifikasi INT AUTO_INCREMENT PRIMARY KEY,
      id_pengguna INT NOT NULL,
      fid VARCHAR(255) NULL,
      tipe_notifikasi ENUM('planting', 'condition_report', 'maintenance') NOT NULL,
      id_lahan INT NULL,
      id_siklus INT NULL,
      id_jadwal INT NULL,
      tanggal_target DATE NOT NULL,
      dedup_key VARCHAR(150) NOT NULL UNIQUE,
      judul VARCHAR(200) NOT NULL,
      isi TEXT NOT NULL,
      payload_json TEXT NULL,
      status_pengiriman ENUM('pending', 'sent', 'failed', 'skipped') DEFAULT 'pending',
      fcm_message_id VARCHAR(255) NULL,
      error_message TEXT NULL,
      retry_count INT DEFAULT 0,
      last_attempt_at TIMESTAMP NULL,
      tanggal_dibuat TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
      tanggal_diubah TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
      INDEX idx_notifikasi_pengguna_tanggal (id_pengguna, tanggal_dibuat),
      INDEX idx_notifikasi_status_retry (status_pengiriman, retry_count),
      FOREIGN KEY (id_pengguna) REFERENCES pengguna(id_pengguna) ON DELETE CASCADE,
      FOREIGN KEY (id_lahan) REFERENCES lahan(id_lahan) ON DELETE SET NULL,
      FOREIGN KEY (id_siklus) REFERENCES siklus_tanam(id_siklus) ON DELETE SET NULL,
      FOREIGN KEY (id_jadwal) REFERENCES jadwal_perawatan(id_jadwal) ON DELETE SET NULL
    ) ENGINE=InnoDB
  `);
}

/**
 * Mengirim notifikasi dengan jaminan deduplikasi (dedup_key), pencatatan riwayat,
 * nonaktifkan FID tidak valid, dan batas retry aman.
 */
async function dispatchNotification({
  db = defaultDb,
  fcmService = defaultFcmService,
  idPengguna,
  type,
  idLahan = null,
  idSiklus = null,
  idJadwal = null,
  tanggalTarget,
  dedupKey,
  title,
  body,
  data = {},
  maxRetry = MAX_RETRY,
}) {
  // 1. Cek deduplikasi di riwayat_notifikasi
  const [existingRows] = await db.query(
    'SELECT id_notifikasi, status_pengiriman, retry_count FROM riwayat_notifikasi WHERE dedup_key = ?',
    [dedupKey]
  );

  let existingId = null;
  let currentRetry = 0;

  if (existingRows.length > 0) {
    const existing = existingRows[0];
    if (existing.status_pengiriman === 'sent') {
      return { status: 'duplicate_skipped', dedupKey };
    }
    if (existing.status_pengiriman === 'failed' && existing.retry_count >= maxRetry) {
      return { status: 'max_retry_reached', dedupKey };
    }
    existingId = existing.id_notifikasi;
    currentRetry = existing.retry_count || 0;
  }

  // 2. Ambil seluruh perangkat aktif milik pengguna
  const [devices] = await db.query(
    'SELECT id_perangkat, fid FROM perangkat_fcm WHERE id_pengguna = ? AND is_active = 1',
    [idPengguna]
  );

  const normalizedData = {
    type,
    id_pengguna: String(idPengguna),
    ...(idLahan != null ? { id_lahan: String(idLahan) } : {}),
    ...(idSiklus != null ? { id_siklus: String(idSiklus) } : {}),
    ...(idJadwal != null ? { id_jadwal: String(idJadwal) } : {}),
    tanggal_target: tanggalTarget,
    ...data,
  };
  const payloadJson = JSON.stringify(normalizedData);

  if (devices.length === 0) {
    if (existingId == null) {
      await db.query(
        `INSERT INTO riwayat_notifikasi
          (id_pengguna, tipe_notifikasi, id_lahan, id_siklus, id_jadwal, tanggal_target, dedup_key, judul, isi, payload_json, status_pengiriman, error_message, retry_count, last_attempt_at)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 'skipped', ?, 0, CURRENT_TIMESTAMP)`,
        [
          idPengguna,
          type,
          idLahan,
          idSiklus,
          idJadwal,
          tanggalTarget,
          dedupKey,
          title,
          body,
          payloadJson,
          'Tidak ada perangkat FCM aktif yang terdaftar untuk akun ini.',
        ]
      );
    } else {
      await db.query(
        `UPDATE riwayat_notifikasi
         SET status_pengiriman = 'skipped',
             error_message = ?,
             last_attempt_at = CURRENT_TIMESTAMP
         WHERE id_notifikasi = ?`,
        ['Tidak ada perangkat FCM aktif yang terdaftar untuk akun ini.', existingId]
      );
    }
    return { status: 'skipped_no_device', dedupKey };
  }

  // 3. Pastikan record log dibuat/diperbarui sebelum kirim
  let logId = existingId;
  if (logId == null) {
    const [insertRes] = await db.query(
      `INSERT INTO riwayat_notifikasi
        (id_pengguna, fid, tipe_notifikasi, id_lahan, id_siklus, id_jadwal, tanggal_target, dedup_key, judul, isi, payload_json, status_pengiriman, retry_count, last_attempt_at)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 'pending', 0, CURRENT_TIMESTAMP)`,
      [
        idPengguna,
        devices[0].fid,
        type,
        idLahan,
        idSiklus,
        idJadwal,
        tanggalTarget,
        dedupKey,
        title,
        body,
        payloadJson,
      ]
    );
    logId = insertRes.insertId;
  }

  // 4. Kirim ke seluruh FID aktif pengguna
  let successMessageId = null;
  let successFid = null;
  const errors = [];

  for (const device of devices) {
    const sendResult = await fcmService.sendToFid({
      fid: device.fid,
      title,
      body,
      data: normalizedData,
    });

    if (sendResult.success) {
      if (!successMessageId) {
        successMessageId = sendResult.messageId;
        successFid = device.fid;
      }
    } else {
      errors.push(`${device.fid}: ${sendResult.code} - ${sendResult.error}`);
      // Nonaktifkan FID yang sudah tidak valid/unregistered agar tidak mengirim ulang
      if (sendResult.permanentDeviceError) {
        await db.query(
          'UPDATE perangkat_fcm SET is_active = 0 WHERE fid = ?',
          [device.fid]
        );
      }
    }
  }

  if (successMessageId) {
    await db.query(
      `UPDATE riwayat_notifikasi
       SET status_pengiriman = 'sent',
           fid = ?,
           fcm_message_id = ?,
           error_message = NULL,
           last_attempt_at = CURRENT_TIMESTAMP
       WHERE id_notifikasi = ?`,
      [successFid, successMessageId, logId]
    );
    return {
      status: 'sent',
      dedupKey,
      messageId: successMessageId,
      fid: successFid,
    };
  }

  const nextRetry = currentRetry + 1;
  const errorSummary = errors.join(' | ').slice(0, 1000);
  await db.query(
    `UPDATE riwayat_notifikasi
     SET status_pengiriman = 'failed',
         error_message = ?,
         retry_count = ?,
         last_attempt_at = CURRENT_TIMESTAMP
     WHERE id_notifikasi = ?`,
    [errorSummary, nextRetry, logId]
  );

  return {
    status: 'failed',
    dedupKey,
    retryCount: nextRetry,
    error: errorSummary,
  };
}

/**
 * A. Pengingat Rencana Tanam (FR-06)
 * - Kirim ketika tanggal_rencana_tanam tiba (WIB).
 * - Hanya untuk siklus berstatus 'Berjalan' (tidak dikirim jika 'Selesai' atau dihapus).
 * - Jika tanggal diubah, dedup_key mengikuti tanggal baru.
 */
async function checkPlantingReminders({
  db = defaultDb,
  fcmService = defaultFcmService,
  tanggalTarget = getJakartaDateString(),
} = {}) {
  const [rows] = await db.query(
    `SELECT s.id_siklus, s.id_lahan, s.komoditas, DATE_FORMAT(s.tanggal_rencana_tanam, '%Y-%m-%d') AS tgl_tanam,
            l.nama_lahan, l.id_pengguna
     FROM siklus_tanam s
     JOIN lahan l ON s.id_lahan = l.id_lahan
     WHERE s.status_siklus = 'Berjalan'
       AND DATE(s.tanggal_rencana_tanam) = ?`,
    [tanggalTarget]
  );

  const results = [];
  for (const row of rows) {
    const dedupKey = `planting:${row.id_siklus}:${tanggalTarget}`;
    const res = await dispatchNotification({
      db,
      fcmService,
      idPengguna: row.id_pengguna,
      type: 'planting',
      idLahan: row.id_lahan,
      idSiklus: row.id_siklus,
      tanggalTarget,
      dedupKey,
      title: `Pengingat Rencana Tanam: ${row.komoditas}`,
      body: `Hari ini adalah tanggal rencana tanam ${row.komoditas} di ${row.nama_lahan}. Segera mulai penanaman!`,
    });
    results.push({ id_siklus: row.id_siklus, ...res });
  }
  return results;
}

/**
 * B. Pengingat Laporan Kondisi Lahan (Modul 2)
 * - Kirim jika belum ada laporan kondisi lahan hari ini untuk siklus aktif ('Berjalan')
 *   yang tanggal rencana tanamnya sudah tiba (<= hari ini).
 * - Tidak dikirim jika laporan hari ini sudah dibuat atau siklus sudah 'Selesai'.
 */
async function checkConditionReportReminders({
  db = defaultDb,
  fcmService = defaultFcmService,
  tanggalTarget = getJakartaDateString(),
} = {}) {
  const [rows] = await db.query(
    `SELECT s.id_siklus, s.id_lahan, s.komoditas, l.nama_lahan, l.id_pengguna
     FROM siklus_tanam s
     JOIN lahan l ON s.id_lahan = l.id_lahan
     WHERE s.status_siklus = 'Berjalan'
       AND DATE(s.tanggal_rencana_tanam) <= ?
       AND NOT EXISTS (
         SELECT 1
         FROM laporan_kondisi lp
         WHERE lp.id_siklus = s.id_siklus
           AND DATE(lp.tanggal_lapor) = ?
       )`,
    [tanggalTarget, tanggalTarget]
  );

  const results = [];
  for (const row of rows) {
    const dedupKey = `condition_report:${row.id_siklus}:${tanggalTarget}`;
    const res = await dispatchNotification({
      db,
      fcmService,
      idPengguna: row.id_pengguna,
      type: 'condition_report',
      idLahan: row.id_lahan,
      idSiklus: row.id_siklus,
      tanggalTarget,
      dedupKey,
      title: 'Pengingat Laporan Kondisi Lahan',
      body: `Anda belum membuat laporan kondisi ${row.komoditas} di ${row.nama_lahan} hari ini. Catat kondisi tanaman sekarang!`,
    });
    results.push({ id_siklus: row.id_siklus, ...res });
  }
  return results;
}

/**
 * C. Pengingat Jadwal Perawatan (Modul 3: FR-19)
 * - Kirim ketika jadwal perawatan jatuh tempo hari ini.
 * - Hanya untuk siklus 'Berjalan'.
 * - Untuk status 'Belum', ikuti tanggal_pelaksanaan.
 * - Untuk status 'Ditunda', ikuti tanggal_ditunda (tanggal baru).
 * - Jangan kirim untuk status 'Selesai'.
 */
async function checkMaintenanceReminders({
  db = defaultDb,
  fcmService = defaultFcmService,
  tanggalTarget = getJakartaDateString(),
} = {}) {
  const [rows] = await db.query(
    `SELECT j.id_jadwal, j.id_siklus, j.id_lahan, j.nama_kegiatan, j.status_pelaksanaan,
            s.komoditas, l.nama_lahan, l.id_pengguna
     FROM jadwal_perawatan j
     JOIN siklus_tanam s ON j.id_siklus = s.id_siklus
     JOIN lahan l ON j.id_lahan = l.id_lahan
     WHERE s.status_siklus = 'Berjalan'
       AND j.status_pelaksanaan != 'Selesai'
       AND (
         (j.status_pelaksanaan = 'Belum' AND DATE(j.tanggal_pelaksanaan) = ?)
         OR
         (j.status_pelaksanaan = 'Ditunda' AND j.tanggal_ditunda IS NOT NULL AND DATE(j.tanggal_ditunda) = ?)
       )`,
    [tanggalTarget, tanggalTarget]
  );

  const results = [];
  for (const row of rows) {
    const dedupKey = `maintenance:${row.id_jadwal}:${tanggalTarget}`;
    const res = await dispatchNotification({
      db,
      fcmService,
      idPengguna: row.id_pengguna,
      type: 'maintenance',
      idLahan: row.id_lahan,
      idSiklus: row.id_siklus,
      idJadwal: row.id_jadwal,
      tanggalTarget,
      dedupKey,
      title: `Pengingat Perawatan: ${row.nama_kegiatan}`,
      body: `Jadwal ${row.nama_kegiatan} (${row.komoditas}) di ${row.nama_lahan} telah jatuh tempo hari ini. Segera laksanakan!`,
    });
    results.push({ id_jadwal: row.id_jadwal, ...res });
  }
  return results;
}

/**
 * Memeriksa apakah record riwayat notifikasi gagal masih valid untuk di-retry.
 */
async function isNotificationStillEligible(db, notifRow, tanggalTarget) {
  if (notifRow.tipe_notifikasi === 'planting') {
    const [rows] = await db.query(
      `SELECT 1 FROM siklus_tanam
       WHERE id_siklus = ? AND status_siklus = 'Berjalan' AND DATE(tanggal_rencana_tanam) = ?`,
      [notifRow.id_siklus, tanggalTarget]
    );
    return rows.length > 0;
  }

  if (notifRow.tipe_notifikasi === 'condition_report') {
    const [rows] = await db.query(
      `SELECT 1 FROM siklus_tanam s
       WHERE s.id_siklus = ? AND s.status_siklus = 'Berjalan'
         AND NOT EXISTS (
           SELECT 1 FROM laporan_kondisi lp
           WHERE lp.id_siklus = s.id_siklus AND DATE(lp.tanggal_lapor) = ?
         )`,
      [notifRow.id_siklus, tanggalTarget]
    );
    return rows.length > 0;
  }

  if (notifRow.tipe_notifikasi === 'maintenance') {
    const [rows] = await db.query(
      `SELECT 1 FROM jadwal_perawatan j
       JOIN siklus_tanam s ON j.id_siklus = s.id_siklus
       WHERE j.id_jadwal = ? AND s.status_siklus = 'Berjalan'
         AND j.status_pelaksanaan != 'Selesai'
         AND (
           (j.status_pelaksanaan = 'Belum' AND DATE(j.tanggal_pelaksanaan) = ?)
           OR
           (j.status_pelaksanaan = 'Ditunda' AND j.tanggal_ditunda IS NOT NULL AND DATE(j.tanggal_ditunda) = ?)
         )`,
      [notifRow.id_jadwal, tanggalTarget, tanggalTarget]
    );
    return rows.length > 0;
  }

  return false;
}

/**
 * Menangani retry secara aman untuk notifikasi yang gagal karena gangguan jaringan sementara.
 */
async function retryFailedNotifications({
  db = defaultDb,
  fcmService = defaultFcmService,
  tanggalTarget = getJakartaDateString(),
  maxRetry = MAX_RETRY,
} = {}) {
  const [failedRows] = await db.query(
    `SELECT * FROM riwayat_notifikasi
     WHERE status_pengiriman = 'failed'
       AND retry_count < ?
       AND DATE(tanggal_target) = ?`,
    [maxRetry, tanggalTarget]
  );

  const results = [];
  for (const row of failedRows) {
    const stillEligible = await isNotificationStillEligible(db, row, tanggalTarget);
    if (!stillEligible) {
      await db.query(
        `UPDATE riwayat_notifikasi
         SET status_pengiriman = 'skipped',
             error_message = 'Dilewati saat retry karena status data sudah berubah.',
             last_attempt_at = CURRENT_TIMESTAMP
         WHERE id_notifikasi = ?`,
        [row.id_notifikasi]
      );
      results.push({ id_notifikasi: row.id_notifikasi, status: 'skipped_stale' });
      continue;
    }

    const res = await dispatchNotification({
      db,
      fcmService,
      idPengguna: row.id_pengguna,
      type: row.tipe_notifikasi,
      idLahan: row.id_lahan,
      idSiklus: row.id_siklus,
      idJadwal: row.id_jadwal,
      tanggalTarget,
      dedupKey: row.dedup_key,
      title: row.judul,
      body: row.isi,
      maxRetry,
    });
    results.push({ id_notifikasi: row.id_notifikasi, ...res });
  }
  return results;
}

/**
 * Menjalankan seluruh pengecekan scheduler secara berurutan.
 */
async function runAllChecks({
  db = defaultDb,
  fcmService = defaultFcmService,
  tanggalTarget = getJakartaDateString(),
  types = ['planting', 'condition_report', 'maintenance'],
  includeRetry = true,
} = {}) {
  const summary = {
    tanggalTarget,
    timezone: JAKARTA_TIMEZONE,
    planting: [],
    condition_report: [],
    maintenance: [],
    retries: [],
  };

  if (types.includes('planting')) {
    summary.planting = await checkPlantingReminders({ db, fcmService, tanggalTarget });
  }
  if (types.includes('condition_report')) {
    summary.condition_report = await checkConditionReportReminders({
      db,
      fcmService,
      tanggalTarget,
    });
  }
  if (types.includes('maintenance')) {
    summary.maintenance = await checkMaintenanceReminders({ db, fcmService, tanggalTarget });
  }
  if (includeRetry) {
    summary.retries = await retryFailedNotifications({ db, fcmService, tanggalTarget });
  }

  return summary;
}

/**
 * Memulai cron job otomatis pada zona waktu Asia/Jakarta.
 */
async function startNotificationScheduler({
  db = defaultDb,
  fcmService = defaultFcmService,
} = {}) {
  if (process.env.FCM_SCHEDULER_ENABLED === 'false' || process.env.NODE_ENV === 'test') {
    return;
  }

  fcmService.initFirebaseAdmin();

  try {
    await ensureNotificationTables(db);
  } catch (error) {
    console.warn('⚠️ Gagal memastikan tabel FCM saat startup:', error.message);
  }

  // 1. Pukul 07:00 WIB: Pengingat rencana tanam & jadwal perawatan
  const morningTask = cron.schedule(
    '0 7 * * *',
    async () => {
      try {
        console.log('⏰ [FCM Scheduler 07:00 WIB] Memeriksa pengingat tanam & perawatan...');
        await runAllChecks({
          db,
          fcmService,
          types: ['planting', 'maintenance'],
        });
      } catch (err) {
        console.error('❌ [FCM Scheduler 07:00 WIB] Error:', err.message);
      }
    },
    { timezone: JAKARTA_TIMEZONE }
  );

  // 2. Pukul 16:00 WIB: Pengingat laporan kondisi lahan harian
  const afternoonTask = cron.schedule(
    '0 16 * * *',
    async () => {
      try {
        console.log('⏰ [FCM Scheduler 16:00 WIB] Memeriksa pengingat laporan kondisi lahan...');
        await runAllChecks({
          db,
          fcmService,
          types: ['condition_report'],
        });
      } catch (err) {
        console.error('❌ [FCM Scheduler 16:00 WIB] Error:', err.message);
      }
    },
    { timezone: JAKARTA_TIMEZONE }
  );

  // 3. Setiap 15 menit: Cek jadwal baru hari ini (tanam/perawatan) & retry kegagalan sementara
  const periodicTask = cron.schedule(
    '*/15 * * * *',
    async () => {
      try {
        await runAllChecks({
          db,
          fcmService,
          types: ['planting', 'maintenance'],
          includeRetry: true,
        });
      } catch (err) {
        console.error('❌ [FCM Scheduler Periodic] Error:', err.message);
      }
    },
    { timezone: JAKARTA_TIMEZONE }
  );

  _cronTasks.push(morningTask, afternoonTask, periodicTask);
  console.log('🔔 Scheduler Notifikasi FCM Aktif (Timezone: Asia/Jakarta)');
}

function stopNotificationScheduler() {
  while (_cronTasks.length > 0) {
    const task = _cronTasks.pop();
    task.stop();
  }
}

module.exports = {
  JAKARTA_TIMEZONE,
  MAX_RETRY,
  getJakartaDateString,
  ensureNotificationTables,
  dispatchNotification,
  checkPlantingReminders,
  checkConditionReportReminders,
  checkMaintenanceReminders,
  retryFailedNotifications,
  runAllChecks,
  startNotificationScheduler,
  stopNotificationScheduler,
};
