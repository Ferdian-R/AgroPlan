const express = require('express');
const { rateLimit } = require('express-rate-limit');
const authenticate = require('../middleware/auth');
const { fail } = require('../middleware/errors');
const upload = require('../middleware/upload');
const c = require('../controllers/apiController');
const notifikasi = require('../controllers/notifikasiController');

const router = express.Router();

// Pembatas percobaan berulang pada endpoint autentikasi (maks. 20 request / 15 menit per IP)
const authLimit = rateLimit({
  windowMs: 15 * 60 * 1000,
  limit: 20,
  standardHeaders: 'draft-7',
  legacyHeaders: false,
  message: { success: false, message: 'Terlalu banyak percobaan. Coba lagi nanti.' },
});

// ── 1. Endpoint Autentikasi Publik (Tanpa JWT) ──
router.post('/auth/register', authLimit, c.register);
router.post('/auth/verify-email', authLimit, c.verifyEmail);
router.post('/auth/resend-otp', authLimit, c.resendOtp);
router.post('/auth/login', authLimit, c.login);
router.post('/auth/google', authLimit, c.googleLogin);
router.post('/auth/forgot-password', authLimit, c.forgotPassword);
router.post('/auth/reset-password', authLimit, c.resetPassword);

// ── Semua endpoint di bawah ini wajib menyertakan JWT Bearer Token ──
router.use(authenticate);

// Profil & manajemen akun aktif
router.get('/auth/me', c.profile);
router.put('/auth/profile', c.updateProfile);
router.put('/auth/change-password', c.changePassword);
router.delete('/auth/account', c.deleteAccount);

router.post('/offline/lahan', upload.single('foto'), c.syncCreateLahan);
router.post('/offline/lahan/edit', c.syncEditLahan);
router.post('/offline/siklus', c.syncCreateSiklus);
router.post('/offline/jadwal/status', c.syncStatusJadwal);
router.post('/offline/laporan', upload.single('foto'), c.syncLaporan);
router.post('/offline/panen', c.syncCreatePanen);

// ── 2. Modul 1: Manajemen Lahan & Siklus Tanam ──
router.get('/lahan', c.listLahan);
router.get('/lahan/:id/foto', c.getLahanFoto);
router.get('/lahan/:id', c.getLahan);
router.post('/lahan', upload.single('foto'), c.createLahan);
router.put('/lahan/:id', upload.single('foto'), c.updateLahan);
router.delete('/lahan/:id', c.deleteLahan);

router.get('/siklus', c.listSiklus);
router.post('/siklus', c.createSiklus);
router.put('/siklus/:id/selesai', c.finishSiklus);
router.put('/siklus/:id/tanggal-tanam', c.changeSiklusDate);

// ── 3. Modul 2: Monitoring Kondisi Lahan & Foto ──
router.get('/laporan', c.listLaporan);
router.get('/laporan/:id/foto', c.getFoto);
router.get('/laporan/:id', c.getLaporan);
router.post('/laporan', upload.single('foto'), c.createLaporan);
router.put('/laporan/:id', upload.single('foto'), c.updateLaporan);
router.delete('/laporan/:id', c.deleteLaporan);

// ── 4. Modul 3: Jadwal Perawatan, Estimasi & Riwayat Panen ──
router.get('/jadwal/estimasi', c.estimasi);
router.get('/jadwal', c.listJadwal);
router.get('/jadwal/:id', c.getJadwal);
router.post('/jadwal', c.createJadwal);
router.put('/jadwal/:id', c.updateJadwal);
router.put('/jadwal/:id/status', c.statusJadwal);
router.delete('/jadwal/:id', c.deleteJadwal);

router.get('/panen', c.listPanen);
router.get('/panen/:id', c.getPanen);
router.post('/panen', c.createPanen);

// ── 5. Push Notification FCM (Berbasis Firebase Installation ID / FID) ──
router.post('/notifikasi/register-device', notifikasi.registerDevice);
router.post('/notifikasi/unregister-device', notifikasi.unregisterDevice);
router.get('/notifikasi/riwayat', notifikasi.getRiwayatNotifikasi);
router.get('/notifikasi/status', notifikasi.getFcmStatus);
router.post('/notifikasi/trigger-scheduler', notifikasi.triggerScheduler);
router.post('/notifikasi/send-test', notifikasi.sendTestNotification);

router.use((req, res) => fail(404, 'Endpoint tidak ditemukan.'));

module.exports = router;
