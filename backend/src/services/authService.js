const queries = require('../repositories/authQueries');
const bcrypt = require('bcryptjs');
const jwt = require('jsonwebtoken');
const store = require('../repositories/store');
const v = require('./validation');
const { fail } = require('../middleware/errors');
function token(user) { return jwt.sign({}, process.env.JWT_SECRET, { subject: String(user.id_pengguna), expiresIn: process.env.JWT_EXPIRES_IN || '12h', algorithm: 'HS256' }); }
exports.register = async (body) => {
  const email = v.text(body.email, 'Email', 100).toLowerCase();
  if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) fail(400, 'Email tidak valid.');
  const password = body.password;
  if (typeof password !== 'string' || !password.trim() || Buffer.byteLength(password, 'utf8') > 72 || password.length < 8) fail(400, 'Password harus minimal 8 karakter dan maksimal 72 byte.');
  const nama = v.text(body.nama, 'Nama', 100); const nomor = v.text(body.nomor_hp, 'Nomor HP', 20, true);
  const hash = await bcrypt.hash(password, 12);
  const result = await store.query(queries.insertPengguna1, [nama,email,hash,nomor]);
  const user = { id_pengguna: result.insertId, nama, email, nomor_hp: nomor }; return { ...user, token: token(user) };
};
exports.login = async (body) => {
  const email = v.text(body.email, 'Email', 100).toLowerCase(); const password = typeof body.password === 'string' ? body.password : '';
  if (!password || Buffer.byteLength(password, 'utf8') > 72) fail(401, 'Email atau kata sandi tidak sesuai.');
  const rows = await store.query(queries.selectPengguna1, [email]); const user = rows[0];
  if (!user || !/^\$2[aby]\$\d\d\$/.test(user.password) || !(await bcrypt.compare(password, user.password))) fail(401, 'Email atau kata sandi tidak sesuai.');
  delete user.password; return { ...user, token: token(user) };
};
exports.profile = async (id) => { const rows = await store.query(queries.selectPengguna2, [id]); if (!rows.length) fail(401, 'Akun tidak ditemukan.'); return rows[0]; };
