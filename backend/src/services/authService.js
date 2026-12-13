const crypto = require('crypto');
const bcrypt = require('bcryptjs');
const jwt = require('jsonwebtoken');
const { OAuth2Client } = require('google-auth-library');
const { getAuth } = require('firebase-admin/auth');
const queries = require('../repositories/authQueries');
const store = require('../repositories/store');
const v = require('./validation');
const emailService = require('./emailService');
const fcmService = require('./fcmService');
const laporanPhotos = require('./laporanService');
const { fail } = require('../middleware/errors');

const MAX_OTP_ATTEMPTS = 5;
const googleClient = new OAuth2Client();
let _googleVerifierOverride = null;

function setGoogleVerifierForTest(fn) {
  _googleVerifierOverride = fn;
}

function token(user) {
  return jwt.sign({}, process.env.JWT_SECRET, {
    subject: String(user.id_pengguna),
    expiresIn: process.env.JWT_EXPIRES_IN || '7d',
    algorithm: 'HS256',
  });
}

function sanitizeUser(user) {
  return {
    id_pengguna: user.id_pengguna,
    nama: user.nama,
    email: user.email,
    nomor_hp: user.nomor_hp ?? null,
    foto_profil: user.foto_profil ?? null,
    auth_provider: user.auth_provider || 'local',
    email_verified: Boolean(Number(user.email_verified ?? 1)),
  };
}

function normalizeEmail(rawEmail) {
  const email = v.text(rawEmail, 'Email', 100).toLowerCase();
  if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) {
    fail(400, 'Format email tidak valid.');
  }
  return email;
}

function validatePassword(rawPassword, fieldName = 'Password') {
  if (
    typeof rawPassword !== 'string' ||
    !rawPassword.trim() ||
    Buffer.byteLength(rawPassword, 'utf8') > 72 ||
    rawPassword.length < 8
  ) {
    fail(400, `${fieldName} harus minimal 8 karakter dan maksimal 72 byte.`);
  }
  if (!/[a-z]/.test(rawPassword) || !/[A-Z]/.test(rawPassword) ||
      !/[0-9]/.test(rawPassword) || !/[^A-Za-z0-9\s]/.test(rawPassword)) {
    fail(400, `${fieldName} harus memuat huruf kecil, huruf besar, angka, dan simbol.`);
  }
  return rawPassword;
}

function validateOtpCode(rawOtp) {
  const otp = v.text(String(rawOtp ?? ''), 'Kode OTP', 6);
  if (!/^\d{6}$/.test(otp)) {
    fail(400, 'Kode OTP harus berupa 6 digit angka.');
  }
  return otp;
}

function hashOtp(email, purpose, otp) {
  return crypto
    .createHmac('sha256', process.env.JWT_SECRET)
    .update(`${email}:${purpose}:${otp}`)
    .digest('hex');
}

function safeCompareHash(a, b) {
  if (typeof a !== 'string' || typeof b !== 'string' || a.length !== b.length) {
    return false;
  }
  return crypto.timingSafeEqual(Buffer.from(a, 'utf8'), Buffer.from(b, 'utf8'));
}

/**
 * Memastikan kolom & tabel autentikasi verifikasi email dan Google Sign-In tersedia.
 */
async function ensureAuthSchema(db = store.db) {
  const [cols] = await db.query(
    `SELECT COLUMN_NAME FROM INFORMATION_SCHEMA.COLUMNS
     WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'pengguna'`
  );
  const existing = new Set(cols.map((c) => c.COLUMN_NAME));

  if (!existing.has('auth_provider')) {
    await db.query(
      "ALTER TABLE pengguna ADD COLUMN auth_provider ENUM('local', 'google') NOT NULL DEFAULT 'local' AFTER nomor_hp"
    );
  }
  if (!existing.has('google_sub')) {
    await db.query(
      'ALTER TABLE pengguna ADD COLUMN google_sub VARCHAR(255) NULL AFTER auth_provider'
    );
  }
  if (!existing.has('email_verified')) {
    await db.query(
      'ALTER TABLE pengguna ADD COLUMN email_verified TINYINT(1) NOT NULL DEFAULT 0 AFTER google_sub'
    );
    await db.query('UPDATE pengguna SET email_verified = 1');
  }

  const [indexes] = await db.query(
    `SELECT INDEX_NAME FROM INFORMATION_SCHEMA.STATISTICS
     WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'pengguna' AND INDEX_NAME = 'idx_pengguna_google_sub'`
  );
  if (indexes.length === 0) {
    await db.query('ALTER TABLE pengguna ADD UNIQUE INDEX idx_pengguna_google_sub (google_sub)');
  }

  await db.query(`
    CREATE TABLE IF NOT EXISTS auth_otp (
      id_otp INT AUTO_INCREMENT PRIMARY KEY,
      email VARCHAR(100) NOT NULL,
      tujuan ENUM('register', 'reset_password') NOT NULL,
      kode_hash VARCHAR(255) NOT NULL,
      expires_at DATETIME NOT NULL,
      attempts INT NOT NULL DEFAULT 0,
      used_at DATETIME NULL,
      tanggal_dibuat TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
      INDEX idx_auth_otp_lookup (email, tujuan, used_at, expires_at)
    ) ENGINE=InnoDB
  `);
}

async function issueAndSendOtp({ email, purpose, nama, connection = undefined, deferSend = false }) {
  const otp = String(crypto.randomInt(100000, 1000000));
  const otpHash = hashOtp(email, purpose, otp);
  await store.query(queries.invalidateOtp, [email, purpose], connection);
  await store.query(queries.insertOtp, [email, purpose, otpHash], connection);
  if (deferSend) {
    return () => emailService.sendOtpEmail({ to: email, otp, purpose, nama });
  }
  await emailService.sendOtpEmail({ to: email, otp, purpose, nama });
  return null;
}

async function verifyOtpRecord({ email, purpose, otp, connection = undefined }) {
  const rows = await store.query(queries.selectLatestActiveOtp, [email, purpose], connection);
  if (!rows.length) {
    fail(400, 'Kode OTP tidak ditemukan atau sudah kedaluwarsa. Silakan kirim ulang kode.');
  }

  const record = rows[0];
  if (Number(record.attempts || 0) >= MAX_OTP_ATTEMPTS) {
    fail(429, 'Terlalu banyak percobaan kode OTP salah. Silakan kirim ulang kode baru.');
  }

  if (new Date(record.expires_at).getTime() < Date.now()) {
    await store.query(queries.markOtpUsed, [record.id_otp], connection);
    fail(400, 'Kode OTP sudah kedaluwarsa. Silakan kirim ulang kode baru.');
  }

  const expectedHash = hashOtp(email, purpose, otp);
  if (!safeCompareHash(record.kode_hash, expectedHash)) {
    await store.query(queries.incrementOtpAttempts, [record.id_otp], connection);
    fail(400, 'Kode OTP tidak sesuai.');
  }

  await store.query(queries.markOtpUsed, [record.id_otp], connection);
}

/**
 * Memverifikasi Google ID Token atau Firebase Auth ID Token secara kriptografis.
 */
async function verifyExternalGoogleToken(idToken) {
  if (_googleVerifierOverride) {
    return _googleVerifierOverride(idToken);
  }

  const allowedAudiences = [
    process.env.GOOGLE_WEB_CLIENT_ID,
    process.env.GOOGLE_ANDROID_CLIENT_ID,
  ]
    .filter(Boolean)
    .flatMap((entry) => entry.split(',').map((s) => s.trim()))
    .filter(Boolean);

  // 1. Coba verifikasi sebagai Google OAuth ID Token terlebih dahulu
  try {
    const ticket = await googleClient.verifyIdToken({
      idToken,
      ...(allowedAudiences.length > 0 ? { audience: allowedAudiences } : {}),
    });
    const payload = ticket.getPayload();
    if (payload && payload.email && payload.email_verified) {
      return {
        sub: payload.sub,
        email: payload.email.toLowerCase(),
        emailVerified: Boolean(payload.email_verified),
        name: payload.name || payload.email.split('@')[0],
        picture: payload.picture || null,
      };
    }
  } catch (_) {
    // Lanjut coba sebagai Firebase ID Token jika Firebase Admin aktif
  }

  // 2. Fallback: verifikasi sebagai Firebase Auth ID Token bila Firebase Admin SDK aktif
  if (fcmService.initFirebaseAdmin()) {
    try {
      const decoded = await getAuth().verifyIdToken(idToken);
      if (decoded && decoded.email && decoded.email_verified) {
        return {
          sub: decoded.firebase?.identities?.['google.com']?.[0] || decoded.uid,
          email: decoded.email.toLowerCase(),
          emailVerified: Boolean(decoded.email_verified),
          name: decoded.name || decoded.email.split('@')[0],
          picture: decoded.picture || null,
        };
      }
    } catch (_) {
      // Token tidak valid
    }
  }

  fail(401, 'Token Google tidak valid atau akun Google belum terverifikasi.');
}

exports.ensureAuthSchema = ensureAuthSchema;
exports.setGoogleVerifierForTest = setGoogleVerifierForTest;

exports.register = async (body) => {
  const email = normalizeEmail(body.email);
  const password = validatePassword(body.password, 'Password');
  const nama = v.text(body.nama, 'Nama', 100);
  const nomor = v.text(body.nomor_hp, 'Nomor HP', 20, true);
  const hash = await bcrypt.hash(password, 12);

  const existingRows = await store.query(queries.selectPengguna1, [email]);
  const existing = existingRows[0];

  if (existing && Number(existing.email_verified ?? 1) === 1) {
    fail(409, 'Email sudah terdaftar.');
  }

  const sendEmail = await store.transaction(async (c) => {
    if (existing) {
      await store.query(
        queries.updatePenggunaPendingRegister,
        [nama, hash, nomor, existing.id_pengguna],
        c
      );
    } else {
      await store.query(
        queries.insertPengguna1,
        [nama, email, hash, nomor, 'local', null, 0],
        c
      );
    }
    return issueAndSendOtp({
      email,
      purpose: 'register',
      nama,
      connection: c,
      deferSend: true,
    });
  });

  await sendEmail();

  return {
    requires_verification: true,
    email,
    nama,
  };
};

exports.verifyEmail = async (body) => {
  const email = normalizeEmail(body.email);
  const otp = validateOtpCode(body.otp);

  const rows = await store.query(queries.selectPengguna1, [email]);
  const user = rows[0];
  if (!user) {
    fail(404, 'Akun tidak ditemukan.');
  }

  await store.transaction(async (c) => {
    await verifyOtpRecord({ email, purpose: 'register', otp, connection: c });
    await store.query(queries.updatePenggunaVerified, [user.id_pengguna], c);
  });

  const verifiedUser = { ...user, email_verified: 1 };
  return { ...sanitizeUser(verifiedUser), token: token(verifiedUser) };
};

exports.resendOtp = async (body) => {
  const email = normalizeEmail(body.email);
  const purpose = v.choice(body.tujuan || 'register', 'Tujuan OTP', ['register', 'reset_password']);

  const rows = await store.query(queries.selectPengguna1, [email]);
  const user = rows[0];

  if (purpose === 'register') {
    if (!user) {
      fail(404, 'Akun tidak ditemukan.');
    }
    if (Number(user.email_verified ?? 0) === 1) {
      fail(400, 'Email sudah terverifikasi. Silakan langsung masuk.');
    }
    await issueAndSendOtp({ email, purpose: 'register', nama: user.nama });
    return { sent: true, email };
  }

  if (user) {
    await issueAndSendOtp({ email, purpose: 'reset_password', nama: user.nama });
  }
  return { sent: true, email };
};

exports.login = async (body) => {
  const email = normalizeEmail(body.email);
  const password = typeof body.password === 'string' ? body.password : '';
  const rows = await store.query(queries.selectPengguna1, [email]);
  const user = rows[0];
  if (!user) {
    fail(401, 'Email belum terdaftar. Periksa kembali email atau buat akun baru.', 'EMAIL_NOT_REGISTERED');
  }
  if (!password || Buffer.byteLength(password, 'utf8') > 72 ||
      typeof user.password !== 'string' || !/^\$2[aby]\$\d\d\$/.test(user.password)) {
    if (user.auth_provider === 'google') {
      fail(401, 'Akun ini terdaftar via Google. Silakan masuk dengan Google atau reset kata sandi.');
    }
    fail(401, 'Kata sandi salah. Periksa kembali atau pilih Lupa Kata Sandi.', 'INCORRECT_PASSWORD');
  }

  const passwordValid = await bcrypt.compare(password, user.password);
  if (!passwordValid) {
    if (user.auth_provider === 'google') {
      fail(401, 'Akun ini terdaftar via Google. Silakan masuk dengan Google atau reset kata sandi.');
    }
    fail(401, 'Kata sandi salah. Periksa kembali atau pilih Lupa Kata Sandi.', 'INCORRECT_PASSWORD');
  }

  if (Number(user.email_verified ?? 1) === 0) {
    fail(
      403,
      'Email belum diverifikasi. Silakan masukkan kode OTP yang dikirim ke email Anda.',
      'EMAIL_NOT_VERIFIED'
    );
  }

  return { ...sanitizeUser(user), token: token(user) };
};

exports.forgotPassword = async (body) => {
  const email = normalizeEmail(body.email);
  const rows = await store.query(queries.selectPengguna1, [email]);
  const user = rows[0];
  if (user) {
    await issueAndSendOtp({ email, purpose: 'reset_password', nama: user.nama });
  }
  return { sent: true, email };
};

exports.resetPassword = async (body) => {
  const email = normalizeEmail(body.email);
  const otp = validateOtpCode(body.otp);
  const newPassword = validatePassword(body.new_password, 'Kata sandi baru');

  const rows = await store.query(queries.selectPengguna1, [email]);
  const user = rows[0];
  if (!user) {
    fail(400, 'Kode OTP tidak valid atau sudah kedaluwarsa.');
  }

  const hash = await bcrypt.hash(newPassword, 12);
  await store.transaction(async (c) => {
    await verifyOtpRecord({ email, purpose: 'reset_password', otp, connection: c });
    await store.query(queries.updatePenggunaPassword, [hash, user.id_pengguna], c);
  });

  return { reset: true, email };
};

exports.googleLogin = async (body) => {
  const idToken = v.text(body.id_token, 'Token Google', 4096);
  const googleUser = await verifyExternalGoogleToken(idToken);
  if (!googleUser || !googleUser.email || !googleUser.emailVerified) {
    fail(401, 'Akun Google tidak terverifikasi.');
  }

  const email = normalizeEmail(googleUser.email);
  const googleSub = v.text(String(googleUser.sub || ''), 'Google ID', 255);

  let rows = await store.query(queries.selectPenggunaByGoogleSub, [googleSub]);
  let user = rows[0];

  if (!user) {
    rows = await store.query(queries.selectPengguna1, [email]);
    user = rows[0];
  }

  if (user) {
    await store.query(queries.updatePenggunaGoogleLink, [
      googleSub,
      googleUser.picture || null,
      user.id_pengguna,
    ]);
    const refreshedRows = await store.query(queries.selectPengguna1, [email]);
    const finalUser = refreshedRows[0] || { ...user, google_sub: googleSub, email_verified: 1 };
    return { ...sanitizeUser(finalUser), token: token(finalUser) };
  }

  const unguessableHash = await bcrypt.hash(crypto.randomBytes(32).toString('hex'), 12);
  const nama = (googleUser.name || email.split('@')[0]).slice(0, 100);
  const result = await store.query(queries.insertPengguna1, [
    nama,
    email,
    unguessableHash,
    null,
    'google',
    googleSub,
    1,
  ]);

  const createdUser = {
    id_pengguna: result.insertId,
    nama,
    email,
    nomor_hp: null,
    foto_profil: googleUser.picture || null,
    auth_provider: 'google',
    email_verified: 1,
  };
  return { ...sanitizeUser(createdUser), token: token(createdUser) };
};

exports.profile = async (id) => {
  const rows = await store.query(queries.selectPengguna2, [id]);
  if (!rows.length) fail(401, 'Akun tidak ditemukan.');
  return sanitizeUser(rows[0]);
};

exports.updateProfile = async (id, body = {}) => {
  const nama = v.text(body.nama, 'Nama', 100);
  const nomorHp = v.text(body.nomor_hp, 'Nomor HP', 20, true);
  const result = await store.query(queries.updatePenggunaProfile, [nama, nomorHp || null, id]);
  if (!result.affectedRows) fail(404, 'Akun tidak ditemukan.');
  return exports.profile(id);
};

exports.changePassword = async (id, body = {}) => {
  const currentPassword = typeof body.current_password === 'string' ? body.current_password : '';
  if (!currentPassword || Buffer.byteLength(currentPassword, 'utf8') > 72) {
    fail(400, 'Kata sandi saat ini wajib diisi.');
  }
  const newPassword = validatePassword(body.new_password, 'Kata sandi baru');

  const rows = await store.query(queries.selectPenggunaWithPasswordById, [id]);
  const user = rows[0];
  if (!user) fail(404, 'Akun tidak ditemukan.');

  const valid =
    /^\$2[aby]\$\d\d\$/.test(user.password || '') &&
    (await bcrypt.compare(currentPassword, user.password));
  if (!valid) {
    if (user.auth_provider === 'google') {
      fail(
        401,
        'Kata sandi saat ini tidak sesuai. Jika akun Google belum memiliki kata sandi, gunakan fitur Lupa Kata Sandi.'
      );
    }
    fail(401, 'Kata sandi saat ini tidak sesuai.');
  }

  if (currentPassword === newPassword) {
    fail(400, 'Kata sandi baru harus berbeda dari kata sandi saat ini.');
  }

  const hash = await bcrypt.hash(newPassword, 12);
  await store.query(queries.updatePenggunaPassword, [hash, id]);
  return { updated: true };
};

exports.deleteAccount = async (id, body = {}) => {
  const rows = await store.query(queries.selectPenggunaWithPasswordById, [id]);
  const user = rows[0];
  if (!user) fail(404, 'Akun tidak ditemukan.');

  const providedPassword = typeof body.password === 'string' ? body.password : '';
  if (user.auth_provider === 'google' && !providedPassword) {
    if (String(body.confirm || '').trim().toUpperCase() !== 'HAPUS') {
      fail(400, 'Ketik HAPUS untuk mengonfirmasi penghapusan akun.');
    }
  } else {
    if (!providedPassword || Buffer.byteLength(providedPassword, 'utf8') > 72) {
      fail(400, 'Kata sandi wajib diisi untuk menghapus akun.');
    }
    const valid =
      /^\$2[aby]\$\d\d\$/.test(user.password || '') &&
      (await bcrypt.compare(providedPassword, user.password));
    if (!valid) {
      fail(401, 'Kata sandi tidak sesuai. Penghapusan akun dibatalkan.');
    }
  }

  const photos = await store.transaction(async (c) => {
    const lahanPhotos = await store.query(queries.selectUserPhotosLahan, [id], c);
    const reportPhotos = await store.query(queries.selectUserPhotosLaporan, [id], c);
    try {
      await store.query(queries.deleteOfflineOperationsByUser, [id], c);
    } catch (_) {
      // Abaikan jika tabel offline_operations belum dimigrasi pada DB lama.
    }
    await store.query(queries.deletePenggunaById, [id], c);
    return [
      ...lahanPhotos.map((r) => r.foto_lahan),
      ...reportPhotos.map((r) => r.foto_url),
    ].filter(Boolean);
  });

  for (const name of photos) {
    await laporanPhotos.erase(name);
  }
  return { deleted: true };
};
