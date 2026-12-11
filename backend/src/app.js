require('dotenv').config();
const express = require('express');
const cors = require('cors');
const { errorHandler } = require('./middleware/errors');

const app = express();

// Aktifkan trust proxy saat dijalankan di balik reverse proxy (Nginx / Railway / Render / Cloudflare)
// agar express-rate-limit membaca IP asli tiap pengguna.
if (process.env.TRUST_PROXY) {
  const raw = process.env.TRUST_PROXY.trim();
  const parsed = raw === 'true' ? 1 : Number.isNaN(Number(raw)) ? raw : Number(raw);
  app.set('trust proxy', parsed);
}

// Konfigurasi CORS (kosong = izinkan semua origin untuk mobile/dev, isi daftar dipisah koma untuk produksi)
const corsOrigin = process.env.CORS_ORIGIN
  ? process.env.CORS_ORIGIN.split(',').map((s) => s.trim()).filter(Boolean)
  : true;

app.use(cors({ origin: corsOrigin }));
app.use(express.json({ limit: '1mb' }));
app.use(express.urlencoded({ extended: false, limit: '1mb' }));
app.use((req, res, next) => {
  if (req.body === undefined) req.body = {};
  next();
});

// Endpoint cek kesehatan proses API
app.get('/api/health', (req, res) => {
  res.json({
    success: true,
    message: 'Proses API berjalan; koneksi database tidak diperiksa.',
    data: { status: 'ok', database_checked: false },
  });
});

// Seluruh endpoint REST API AgroPlan
app.use('/api', require('./routes/api'));

// Fallback 404 & error handler terpusat
app.use((req, res) => {
  res.status(404).json({ success: false, message: 'Endpoint tidak ditemukan.' });
});
app.use(errorHandler);

module.exports = app;
