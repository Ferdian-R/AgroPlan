const crypto = require('crypto');
const { query } = require('../repositories/store');
const { asyncRoute, fail } = require('../middleware/errors');
const fcmService = require('../services/fcmService');
const notificationScheduler = require('../services/notificationScheduler');

const VALID_TYPES = new Set(['planting', 'condition_report', 'maintenance']);

/**
 * POST /api/notifikasi/register-device
 * Mendaftarkan atau memperbarui Firebase Installation ID (FID) milik pengguna terautentikasi (JWT).
 */
exports.registerDevice = asyncRoute(async (req, res) => {
  const userId = req.userId;
  const fid = typeof req.body.fid === 'string' ? req.body.fid.trim() : '';
  const platform =
    typeof req.body.platform === 'string' && req.body.platform.trim()
      ? req.body.platform.trim().slice(0, 30)
      : 'android';
  const appVersion =
    typeof req.body.app_version === 'string' && req.body.app_version.trim()
      ? req.body.app_version.trim().slice(0, 30)
      : null;

  if (!fid || fid.length < 6 || fid.length > 255) {
    fail(400, 'Field fid wajib diisi dengan format yang valid.');
  }

  // Upsert berdasarkan FID unik; jika perangkat berpindah akun, FID langsung dialihkan ke req.userId
  await query(
    `INSERT INTO perangkat_fcm (id_pengguna, fid, platform, app_version, is_active, last_seen_at)
     VALUES (?, ?, ?, ?, 1, NOW())
     ON DUPLICATE KEY UPDATE
       id_pengguna = VALUES(id_pengguna),
       platform = VALUES(platform),
       app_version = VALUES(app_version),
       is_active = 1,
       last_seen_at = NOW()`,
    [userId, fid, platform, appVersion]
  );

  return res.status(200).json({
    success: true,
    message: 'Perangkat FCM (FID) berhasil didaftarkan.',
    data: {
      id_pengguna: userId,
      fid,
      platform,
      app_version: appVersion,
      is_active: true,
    },
  });
});

/**
 * POST /api/notifikasi/unregister-device
 * Menonaktifkan FID perangkat milik pengguna saat logout atau unregister.
 */
exports.unregisterDevice = asyncRoute(async (req, res) => {
  const userId = req.userId;
  const fid = typeof req.body.fid === 'string' ? req.body.fid.trim() : '';

  if (!fid) {
    fail(400, 'Field fid wajib diisi untuk unregister perangkat.');
  }

  await query(
    `UPDATE perangkat_fcm
     SET is_active = 0, last_seen_at = NOW()
     WHERE fid = ? AND id_pengguna = ?`,
    [fid, userId]
  );

  return res.status(200).json({
    success: true,
    message: 'Perangkat FCM berhasil dinonaktifkan.',
    data: null,
  });
});

/**
 * GET /api/notifikasi/riwayat
 * Mengambil riwayat pengiriman push notification FCM milik pengguna terautentikasi.
 */
exports.getRiwayatNotifikasi = asyncRoute(async (req, res) => {
  const userId = req.userId;
  const limitRaw = parseInt(req.query.limit, 10);
  const limit = Number.isFinite(limitRaw) ? Math.min(Math.max(limitRaw, 1), 100) : 30;

  const rows = await query(
    `SELECT id_notifikasi, id_pengguna, tipe_notifikasi, id_lahan, id_siklus, id_jadwal,
            DATE_FORMAT(tanggal_target, '%Y-%m-%d') AS tanggal_target,
            judul, isi, payload_json, status_pengiriman, fcm_message_id,
            error_message, retry_count, tanggal_dibuat
     FROM riwayat_notifikasi
     WHERE id_pengguna = ?
     ORDER BY tanggal_dibuat DESC, id_notifikasi DESC
     LIMIT ?`,
    [userId, limit]
  );

  return res.status(200).json({
    success: true,
    message: 'Riwayat notifikasi berhasil dimuat.',
    data: rows,
  });
});

/**
 * GET /api/notifikasi/status
 * Status konfigurasi Firebase Admin SDK & jumlah perangkat FID aktif milik pengguna.
 */
exports.getFcmStatus = asyncRoute(async (req, res) => {
  const userId = req.userId;
  const status = fcmService.getFcmStatus();
  const rows = await query(
    `SELECT COUNT(*) AS total_aktif
     FROM perangkat_fcm
     WHERE id_pengguna = ? AND is_active = 1`,
    [userId]
  );

  return res.status(200).json({
    success: true,
    message: 'Status layanan FCM berhasil dimuat.',
    data: {
      ...status,
      active_device_count: Number(rows[0]?.total_aktif || 0),
    },
  });
});

function verifySchedulerAccess(req) {
  const configuredSecret = (process.env.SCHEDULER_SECRET || '').trim();
  if (configuredSecret) {
    const provided = String(req.get('X-Scheduler-Secret') || '');
    const a = Buffer.from(configuredSecret, 'utf8');
    const b = Buffer.from(provided, 'utf8');
    if (a.length !== b.length || !crypto.timingSafeEqual(a, b)) {
      fail(403, 'Akses ditolak. Header X-Scheduler-Secret tidak valid.');
    }
    return;
  }

  if (
    process.env.NODE_ENV === 'production' &&
    process.env.ALLOW_PUBLIC_SCHEDULER_TRIGGER !== 'true'
  ) {
    fail(
      403,
      'Endpoint trigger-scheduler dinonaktifkan di mode produksi tanpa SCHEDULER_SECRET.'
    );
  }
}

/**
 * POST /api/notifikasi/trigger-scheduler
 * Memicu pemeriksaan scheduler FCM secara manual (untuk verifikasi/admin).
 */
exports.triggerScheduler = asyncRoute(async (req, res) => {
  verifySchedulerAccess(req);
  const tanggal =
    typeof req.body?.tanggal === 'string' && /^\d{4}-\d{2}-\d{2}$/.test(req.body.tanggal)
      ? req.body.tanggal
      : undefined;

  const summary = await notificationScheduler.runAllChecks({ tanggalTarget: tanggal });
  return res.status(200).json({
    success: true,
    message: 'Scheduler notifikasi FCM berhasil dijalankan.',
    data: summary,
  });
});

exports.verifySchedulerAccess = verifySchedulerAccess;

/**
 * POST /api/notifikasi/send-test
 * Mengirim push notification uji coba ke seluruh perangkat FID aktif milik pengguna terautentikasi.
 */
exports.sendTestNotification = asyncRoute(async (req, res) => {
  const userId = req.userId;
  const type = VALID_TYPES.has(req.body.type) ? req.body.type : 'planting';
  const idLahan = req.body.id_lahan ? Number(req.body.id_lahan) : null;
  const idSiklus = req.body.id_siklus ? Number(req.body.id_siklus) : null;
  const idJadwal = req.body.id_jadwal ? Number(req.body.id_jadwal) : null;

  const devices = await query(
    `SELECT fid FROM perangkat_fcm WHERE id_pengguna = ? AND is_active = 1`,
    [userId]
  );

  if (!devices.length) {
    fail(404, 'Belum ada perangkat FID aktif yang terdaftar untuk akun ini.');
  }

  const defaultCopy = {
    planting: {
      title: 'Pengingat Rencana Tanam AgroPlan',
      body: 'Tanggal rencana tanam Anda telah tiba. Ketuk untuk membuka detail siklus tanam.',
    },
    condition_report: {
      title: 'Pengingat Laporan Kondisi Lahan',
      body: 'Anda belum membuat laporan kondisi lahan hari ini. Ketuk untuk melaporkan sekarang.',
    },
    maintenance: {
      title: 'Pengingat Jadwal Perawatan',
      body: 'Ada jadwal perawatan tanaman yang jatuh tempo. Ketuk untuk membuka daftar perawatan.',
    },
  }[type];

  const title =
    typeof req.body.title === 'string' && req.body.title.trim()
      ? req.body.title.trim().slice(0, 200)
      : defaultCopy.title;
  const body =
    typeof req.body.body === 'string' && req.body.body.trim()
      ? req.body.body.trim().slice(0, 500)
      : defaultCopy.body;

  const dataPayload = {
    type,
    id_pengguna: String(userId),
    ...(idLahan ? { id_lahan: String(idLahan) } : {}),
    ...(idSiklus ? { id_siklus: String(idSiklus) } : {}),
    ...(idJadwal ? { id_jadwal: String(idJadwal) } : {}),
  };

  const results = [];
  for (const dev of devices) {
    const sendRes = await fcmService.sendToFid({
      fid: dev.fid,
      title,
      body,
      data: dataPayload,
    });
    results.push({ fid: dev.fid, ...sendRes });
  }

  const anySent = results.some((r) => r.success);
  return res.status(anySent ? 200 : 503).json({
    success: anySent,
    message: anySent
      ? 'Push notification uji coba berhasil dikirim melalui FCM.'
      : results[0]?.error || results[0]?.errorMessage || 'Gagal mengirim push notification FCM.',
    data: { results },
  });
});
