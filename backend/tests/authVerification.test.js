process.env.JWT_SECRET = 'test-only-012345678901234567890123456789';
const { test, after } = require('node:test');
const assert = require('node:assert/strict');
const bcrypt = require('bcryptjs');
const store = require('../src/repositories/store');
const emailService = require('../src/services/emailService');
const authService = require('../src/services/authService');
const app = require('../src/app');

const server = app.listen(0, '127.0.0.1');
after(async () => {
  emailService.setMailTransportForTest(null);
  authService.setGoogleVerifierForTest(null);
  await new Promise((r) => server.close(r));
  await store.db.end();
});

async function req(url, options = {}) {
  const r = await fetch(`http://127.0.0.1:${server.address().port}${url}`, options);
  return { status: r.status, body: await r.json() };
}

test('login membedakan email belum terdaftar dan kata sandi salah', async () => {
  const originalQuery = store.query;
  const hash = await bcrypt.hash('sandibenar', 4);
  store.query = async (_sql, params) => params[0] === 'petani@example.com'
    ? [{ id_pengguna: 1, email: params[0], password: hash, auth_provider: 'local', email_verified: 1 }]
    : [];
  try {
    const send = (email, password) => req('/api/auth/login', {
      method: 'POST', headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email, password }),
    });
    const unknown = await send('baru@example.com', 'sandi');
    assert.equal(unknown.status, 401);
    assert.equal(unknown.body.code, 'EMAIL_NOT_REGISTERED');
    const incorrect = await send('petani@example.com', 'sandi');
    assert.equal(incorrect.status, 401);
    assert.equal(incorrect.body.code, 'INCORRECT_PASSWORD');
    assert.equal((await send('petani@example.com', 'sandibenar')).status, 200);
  } finally {
    store.query = originalQuery;
  }
});

function createInMemoryAuthStore() {
  const users = [];
  const otps = [];
  let nextUserId = 1;
  let nextOtpId = 1;

  const originalQuery = store.query;
  const originalTx = store.transaction;

  store.transaction = async (action) => action({});
  store.query = async (sql, p = []) => {
    if (sql.startsWith('SELECT id_pengguna,nama,email,nomor_hp,password,auth_provider,google_sub,email_verified')) {
      const found = users.find((u) => u.email === p[0]);
      return found ? [{ ...found }] : [];
    }
    if (sql.startsWith('SELECT id_pengguna,nama,email,nomor_hp,password,auth_provider,google_sub,email_verified,foto_profil FROM pengguna WHERE google_sub')) {
      const found = users.find((u) => u.google_sub === p[0]);
      return found ? [{ ...found }] : [];
    }
    if (sql.startsWith('INSERT INTO pengguna')) {
      if (users.some((u) => u.email === p[1])) {
        const err = new Error('dup');
        err.code = 'ER_DUP_ENTRY';
        throw err;
      }
      const user = {
        id_pengguna: nextUserId++,
        nama: p[0],
        email: p[1],
        password: p[2],
        nomor_hp: p[3],
        auth_provider: p[4],
        google_sub: p[5],
        email_verified: p[6],
        foto_profil: null,
      };
      users.push(user);
      return { insertId: user.id_pengguna };
    }
    if (sql.startsWith('UPDATE pengguna SET nama = ?')) {
      const u = users.find((x) => x.id_pengguna === p[3] && x.email_verified === 0);
      if (u) {
        u.nama = p[0];
        u.password = p[1];
        u.nomor_hp = p[2];
      }
      return { affectedRows: u ? 1 : 0 };
    }
    if (sql.startsWith('UPDATE pengguna SET email_verified = 1')) {
      const u = users.find((x) => x.id_pengguna === p[0]);
      if (u) u.email_verified = 1;
      return { affectedRows: u ? 1 : 0 };
    }
    if (sql.startsWith('UPDATE pengguna SET google_sub = ?')) {
      const u = users.find((x) => x.id_pengguna === p[2]);
      if (u) {
        u.google_sub = p[0];
        u.email_verified = 1;
        u.foto_profil = u.foto_profil || p[1];
      }
      return { affectedRows: u ? 1 : 0 };
    }
    if (sql.startsWith('UPDATE pengguna SET password = ?')) {
      const u = users.find((x) => x.id_pengguna === p[1]);
      if (u) {
        u.password = p[0];
        u.email_verified = 1;
      }
      return { affectedRows: u ? 1 : 0 };
    }
    if (sql.startsWith('UPDATE auth_otp SET used_at = NOW() WHERE email')) {
      for (const o of otps) {
        if (o.email === p[0] && o.tujuan === p[1] && o.used_at == null) {
          o.used_at = new Date();
        }
      }
      return { affectedRows: 1 };
    }
    if (sql.startsWith('INSERT INTO auth_otp')) {
      const row = {
        id_otp: nextOtpId++,
        email: p[0],
        tujuan: p[1],
        kode_hash: p[2],
        expires_at: new Date(Date.now() + 10 * 60 * 1000),
        attempts: 0,
        used_at: null,
      };
      otps.push(row);
      return { insertId: row.id_otp };
    }
    if (sql.startsWith('SELECT id_otp, email, tujuan, kode_hash')) {
      const active = otps
        .filter((o) => o.email === p[0] && o.tujuan === p[1] && o.used_at == null)
        .sort((a, b) => b.id_otp - a.id_otp);
      return active.length ? [{ ...active[0] }] : [];
    }
    if (sql.startsWith('UPDATE auth_otp SET attempts = attempts + 1')) {
      const o = otps.find((x) => x.id_otp === p[0]);
      if (o) o.attempts += 1;
      return { affectedRows: o ? 1 : 0 };
    }
    if (sql.startsWith('UPDATE auth_otp SET used_at = NOW() WHERE id_otp')) {
      const o = otps.find((x) => x.id_otp === p[0]);
      if (o) o.used_at = new Date();
      return { affectedRows: o ? 1 : 0 };
    }
    throw new Error(`Unexpected SQL: ${sql}`);
  };

  return {
    users,
    otps,
    restore() {
      store.query = originalQuery;
      store.transaction = originalTx;
    },
  };
}

test('Alur OTP register, blokir login sebelum verifikasi, batas salah OTP, dan reset kata sandi', async () => {
  const mem = createInMemoryAuthStore();
  let lastSentOtp = null;
  emailService.setMailTransportForTest({
    sendMail: async (msg) => {
      const match = String(msg.text).match(/\b(\d{6})\b/);
      lastSentOtp = match ? match[1] : null;
    },
  });

  const headers = { 'Content-Type': 'application/json' };
  try {
    // 1. Register -> tidak menerbitkan token sebelum verifikasi OTP
    const regRes = await req('/api/auth/register', {
      method: 'POST',
      headers,
      body: JSON.stringify({
        nama: 'Budi Petani',
        email: 'budi.petani@gmail.com',
        password: 'Password123!',
        nomor_hp: '081234567890',
      }),
    });
    assert.equal(regRes.status, 201);
    assert.equal(regRes.body.data.requires_verification, true);
    assert.equal(regRes.body.data.token, undefined);
    assert.match(String(lastSentOtp), /^\d{6}$/);

    // 2. Login sebelum verifikasi OTP -> ditolak 403 EMAIL_NOT_VERIFIED
    const unverifiedLogin = await req('/api/auth/login', {
      method: 'POST',
      headers,
      body: JSON.stringify({
        email: 'budi.petani@gmail.com',
        password: 'Password123!',
      }),
    });
    assert.equal(unverifiedLogin.status, 403);
    assert.equal(unverifiedLogin.body.code, 'EMAIL_NOT_VERIFIED');

    // 3. Salah OTP 5x -> terkunci (429), lalu resend OTP bekerja
    for (let i = 0; i < 5; i++) {
      const wrongOtp = lastSentOtp === '000000' ? '111111' : '000000';
      const badRes = await req('/api/auth/verify-email', {
        method: 'POST',
        headers,
        body: JSON.stringify({ email: 'budi.petani@gmail.com', otp: wrongOtp }),
      });
      assert.equal(badRes.status, 400);
    }
    const lockedRes = await req('/api/auth/verify-email', {
      method: 'POST',
      headers,
      body: JSON.stringify({ email: 'budi.petani@gmail.com', otp: lastSentOtp }),
    });
    assert.equal(lockedRes.status, 429);

    const resendRes = await req('/api/auth/resend-otp', {
      method: 'POST',
      headers,
      body: JSON.stringify({ email: 'budi.petani@gmail.com', tujuan: 'register' }),
    });
    assert.equal(resendRes.status, 200);

    // 4. Verifikasi OTP benar -> dapat JWT token
    const verifyRes = await req('/api/auth/verify-email', {
      method: 'POST',
      headers,
      body: JSON.stringify({ email: 'budi.petani@gmail.com', otp: lastSentOtp }),
    });
    assert.equal(verifyRes.status, 200);
    assert.ok(verifyRes.body.data.token);
    assert.equal(verifyRes.body.data.email_verified, true);

    // 5. Lupa kata sandi & reset kata sandi
    const forgotRes = await req('/api/auth/forgot-password', {
      method: 'POST',
      headers,
      body: JSON.stringify({ email: 'budi.petani@gmail.com' }),
    });
    assert.equal(forgotRes.status, 200);

    const resetRes = await req('/api/auth/reset-password', {
      method: 'POST',
      headers,
      body: JSON.stringify({
        email: 'budi.petani@gmail.com',
        otp: lastSentOtp,
        new_password: 'PasswordBaru456!',
      }),
    });
    assert.equal(resetRes.status, 200);
    assert.equal(await bcrypt.compare('PasswordBaru456!', mem.users[0].password), true);

    const loginAfterReset = await req('/api/auth/login', {
      method: 'POST',
      headers,
      body: JSON.stringify({
        email: 'budi.petani@gmail.com',
        password: 'PasswordBaru456!',
      }),
    });
    assert.equal(loginAfterReset.status, 200);
    assert.ok(loginAfterReset.body.data.token);
  } finally {
    mem.restore();
    emailService.setMailTransportForTest(null);
  }
});

test('Google Sign-In memverifikasi token Gmail, membuat akun terverifikasi, dan menautkan akun', async () => {
  const mem = createInMemoryAuthStore();
  const headers = { 'Content-Type': 'application/json' };
  try {
    authService.setGoogleVerifierForTest(async (token) => {
      if (token === 'valid-gmail-token') {
        return {
          sub: 'google-sub-12345',
          email: 'adindaqueen1996@gmail.com',
          emailVerified: true,
          name: 'Adinda Queen',
          picture: 'https://lh3.googleusercontent.com/avatar.png',
        };
      }
      return {
        sub: 'google-sub-unverified',
        email: 'fake@gmail.com',
        emailVerified: false,
        name: 'Fake',
      };
    });

    // Token belum terverifikasi ditolak 401
    const rejected = await req('/api/auth/google', {
      method: 'POST',
      headers,
      body: JSON.stringify({ id_token: 'unverified-token' }),
    });
    assert.equal(rejected.status, 401);

    // Token Gmail valid membuat akun baru terverifikasi & menerbitkan JWT
    const login1 = await req('/api/auth/google', {
      method: 'POST',
      headers,
      body: JSON.stringify({ id_token: 'valid-gmail-token' }),
    });
    assert.equal(login1.status, 200);
    assert.ok(login1.body.data.token);
    assert.equal(login1.body.data.email, 'adindaqueen1996@gmail.com');
    assert.equal(login1.body.data.auth_provider, 'google');
    assert.equal(login1.body.data.email_verified, true);
    assert.equal(mem.users.length, 1);

    // Login ulang dengan akun Google yang sama tidak menduplikasi akun
    const login2 = await req('/api/auth/google', {
      method: 'POST',
      headers,
      body: JSON.stringify({ id_token: 'valid-gmail-token' }),
    });
    assert.equal(login2.status, 200);
    assert.equal(mem.users.length, 1);
  } finally {
    mem.restore();
    authService.setGoogleVerifierForTest(null);
  }
});
