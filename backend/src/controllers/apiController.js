const auth = require('../services/authService');
const lahan = require('../services/lahanService');
const siklus = require('../services/siklusService');
const laporan = require('../services/laporanService');
const jadwal = require('../services/perawatanService');
const panen = require('../services/panenService');
const { asyncRoute } = require('../middleware/errors');
const offlineLahan = require('../services/offlineLahanService');
const offlineJadwal = require('../services/offlineJadwalService');
const offlineLaporan = require('../services/offlineLaporanService');
const offlineSiklus = require('../services/offlineSiklusService');
const offlinePanen = require('../services/offlinePanenService');

// Helper standar format respons JSON AgroPlan
const respond = (res, data, message = 'Berhasil.', status = 200) =>
  res.status(status).json({ success: true, message, data: data ?? null });

// ── Autentikasi ──
exports.register = asyncRoute(async (req, res) =>
  respond(res, await auth.register(req.body), 'Kode OTP verifikasi telah dikirim ke email Anda.', 201)
);
exports.verifyEmail = asyncRoute(async (req, res) =>
  respond(res, await auth.verifyEmail(req.body), 'Email berhasil diverifikasi.')
);
exports.resendOtp = asyncRoute(async (req, res) =>
  respond(res, await auth.resendOtp(req.body), 'Kode OTP berhasil dikirim ulang.')
);
exports.login = asyncRoute(async (req, res) =>
  respond(res, await auth.login(req.body), 'Login berhasil.')
);
exports.googleLogin = asyncRoute(async (req, res) =>
  respond(res, await auth.googleLogin(req.body), 'Login Google berhasil.')
);
exports.forgotPassword = asyncRoute(async (req, res) =>
  respond(
    res,
    await auth.forgotPassword(req.body),
    'Jika email terdaftar, kode OTP reset kata sandi telah dikirim.'
  )
);
exports.resetPassword = asyncRoute(async (req, res) =>
  respond(res, await auth.resetPassword(req.body), 'Kata sandi berhasil diperbarui. Silakan masuk.')
);
exports.profile = asyncRoute(async (req, res) =>
  respond(res, await auth.profile(req.userId))
);
exports.updateProfile = asyncRoute(async (req, res) =>
  respond(res, await auth.updateProfile(req.userId, req.body), 'Profil berhasil diperbarui.')
);
exports.changePassword = asyncRoute(async (req, res) =>
  respond(res, await auth.changePassword(req.userId, req.body), 'Kata sandi berhasil diperbarui.')
);
exports.deleteAccount = asyncRoute(async (req, res) =>
  respond(res, await auth.deleteAccount(req.userId, req.body), 'Akun Anda telah dihapus permanen.')
);

// ── Modul 1: Lahan & Siklus Tanam ──
exports.listLahan = asyncRoute(async (req, res) =>
  respond(res, await lahan.list(req.userId))
);
exports.syncCreateLahan = asyncRoute(async (req, res) =>
  respond(res, await offlineLahan.createLahan(req.userId, req.body, req.file), 'Lahan baru tersinkron.', 201)
);
exports.syncEditLahan = asyncRoute(async (req, res) =>
  respond(res, await offlineLahan.editLahan(req.userId, req.body), 'Perubahan lahan tersinkron.')
);
exports.syncCreateSiklus = asyncRoute(async (req, res) =>
  respond(res, await offlineSiklus.createSiklus(req.userId, req.body), 'Siklus tanam tersinkron.', 201)
);
exports.syncCreatePanen = asyncRoute(async (req, res) =>
  respond(res, await offlinePanen.createPanen(req.userId, req.body), 'Catatan panen tersinkron.', 201)
);
exports.syncStatusJadwal = asyncRoute(async (req, res) =>
  respond(res, await offlineJadwal.changeStatus(req.userId, req.body), 'Status perawatan tersinkron.')
);
exports.syncLaporan = asyncRoute(async (req, res) =>
  respond(res, await offlineLaporan.create(req.userId, req.body, req.file), 'Laporan tersinkron.', 201)
);
exports.getLahan = asyncRoute(async (req, res) =>
  respond(res, await lahan.get(req.userId, req.params.id))
);
exports.createLahan = asyncRoute(async (req, res) =>
  respond(res, await lahan.create(req.userId, req.body, req.file), 'Lahan ditambahkan.', 201)
);
exports.updateLahan = asyncRoute(async (req, res) =>
  respond(res, await lahan.update(req.userId, req.params.id, req.body, req.file), 'Lahan diperbarui.')
);
exports.getLahanFoto = asyncRoute(async (req, res) => {
  const filePath = await lahan.photo(req.userId, req.params.id);
  res.set('Cache-Control', 'private, no-store');
  if (typeof filePath === 'string') res.sendFile(filePath);
  else res.type(filePath.name).send(filePath.data);
});
exports.deleteLahan = asyncRoute(async (req, res) => {
  await lahan.remove(req.userId, req.params.id);
  respond(res, null, 'Lahan dihapus.');
});

exports.listSiklus = asyncRoute(async (req, res) =>
  respond(res, await siklus.list(req.userId, req.query))
);
exports.createSiklus = asyncRoute(async (req, res) =>
  respond(res, await siklus.create(req.userId, req.body), 'Siklus dibuat.', 201)
);
exports.finishSiklus = asyncRoute(async (req, res) => {
  await siklus.finish(req.userId, req.params.id);
  respond(res, null, 'Siklus selesai.');
});
exports.changeSiklusDate = asyncRoute(async (req, res) =>
  respond(res, await siklus.changeDate(req.userId, req.params.id, req.body), 'Tanggal diperbarui.')
);

// ── Modul 2: Laporan Kondisi Lahan ──
exports.listLaporan = asyncRoute(async (req, res) =>
  respond(res, await laporan.list(req.userId, req.query))
);
exports.getLaporan = asyncRoute(async (req, res) =>
  respond(res, await laporan.get(req.userId, req.params.id))
);
exports.getFoto = asyncRoute(async (req, res) => {
  const filePath = await laporan.photo(req.userId, req.params.id);
  res.set('Cache-Control', 'private, no-store');
  if (typeof filePath === 'string') res.sendFile(filePath);
  else res.type(filePath.name).send(filePath.data);
});
exports.createLaporan = asyncRoute(async (req, res) =>
  respond(res, await laporan.create(req.userId, req.body, req.file), 'Laporan dibuat.', 201)
);
exports.updateLaporan = asyncRoute(async (req, res) =>
  respond(res, await laporan.update(req.userId, req.params.id, req.body, req.file), 'Laporan diperbarui.')
);
exports.deleteLaporan = asyncRoute(async (req, res) => {
  await laporan.remove(req.userId, req.params.id);
  respond(res, null, 'Laporan dihapus.');
});

// ── Modul 3: Jadwal Perawatan & Panen ──
exports.estimasi = asyncRoute(async (req, res) =>
  respond(res, await jadwal.estimasi(req.userId))
);
exports.listJadwal = asyncRoute(async (req, res) =>
  respond(res, await jadwal.list(req.userId, req.query))
);
exports.getJadwal = asyncRoute(async (req, res) =>
  respond(res, await jadwal.get(req.userId, req.params.id))
);
exports.createJadwal = asyncRoute(async (req, res) =>
  respond(res, await jadwal.create(req.userId, req.body), 'Jadwal dibuat.', 201)
);
exports.updateJadwal = asyncRoute(async (req, res) =>
  respond(res, await jadwal.update(req.userId, req.params.id, req.body), 'Jadwal diperbarui.')
);
exports.statusJadwal = asyncRoute(async (req, res) => {
  await jadwal.status(req.userId, req.params.id, req.body);
  respond(res, null, 'Status diperbarui.');
});
exports.deleteJadwal = asyncRoute(async (req, res) => {
  await jadwal.remove(req.userId, req.params.id);
  respond(res, null, 'Jadwal dihapus.');
});

exports.listPanen = asyncRoute(async (req, res) =>
  respond(res, await panen.list(req.userId))
);
exports.getPanen = asyncRoute(async (req, res) =>
  respond(res, await panen.get(req.userId, req.params.id))
);
exports.createPanen = asyncRoute(async (req, res) =>
  respond(res, await panen.create(req.userId, req.body), 'Panen dicatat.', 201)
);
