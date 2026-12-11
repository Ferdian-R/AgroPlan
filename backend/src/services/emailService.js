const nodemailer = require('nodemailer');
const { fail } = require('../middleware/errors');

let _transportOverride = null;

function setMailTransportForTest(transport) {
  _transportOverride = transport;
}

function isSmtpConfigured() {
  return Boolean(process.env.SMTP_USER && process.env.SMTP_PASS);
}

function buildTransport() {
  if (_transportOverride) return _transportOverride;

  const host = process.env.SMTP_HOST || 'smtp.gmail.com';
  const port = Number(process.env.SMTP_PORT || 465);
  const secure = process.env.SMTP_SECURE
    ? process.env.SMTP_SECURE === 'true'
    : port === 465;

  return nodemailer.createTransport({
    host,
    port,
    secure,
    auth: {
      user: process.env.SMTP_USER,
      pass: process.env.SMTP_PASS,
    },
  });
}

/**
 * Mengirim kode OTP verifikasi email / reset kata sandi melalui SMTP Gmail.
 */
async function sendOtpEmail({ to, otp, purpose, nama }) {
  const isRegister = purpose === 'register';
  const subject = isRegister
    ? 'Kode Verifikasi Pendaftaran AgroPlan'
    : 'Kode Reset Kata Sandi AgroPlan';

  const greetingName = nama && nama.trim() ? nama.trim() : 'Petani AgroPlan';
  const actionText = isRegister
    ? 'menyelesaikan pendaftaran akun AgroPlan Anda'
    : 'mengatur ulang kata sandi akun AgroPlan Anda';

  const text = [
    `Halo ${greetingName},`,
    '',
    `Gunakan kode OTP berikut untuk ${actionText}:`,
    `Kode OTP: ${otp}`,
    '',
    'Kode ini berlaku selama 10 menit. Jangan bagikan kode ini kepada siapa pun.',
  ].join('\n');

  const html = `
    <div style="font-family: Arial, sans-serif; max-width: 520px; margin: 0 auto; color: #1a2e26;">
      <h2 style="color: #1b6b48;">AgroPlan</h2>
      <p>Halo <strong>${greetingName.replace(/[<>&"]/g, '')}</strong>,</p>
      <p>Gunakan kode OTP berikut untuk ${actionText}:</p>
      <div style="background: #f0f9f4; border: 1px solid #cce7d8; border-radius: 10px; padding: 16px; text-align: center; margin: 20px 0;">
        <span style="font-size: 28px; font-weight: bold; letter-spacing: 6px; color: #1b6b48;">${otp}</span>
      </div>
      <p style="font-size: 13px; color: #52635c;">Kode ini berlaku selama <strong>10 menit</strong>. Jangan bagikan kode ini kepada siapa pun.</p>
    </div>
  `;

  if (!_transportOverride && !isSmtpConfigured()) {
    if (process.env.AUTH_DEV_CONSOLE_OTP === 'true' && process.env.NODE_ENV !== 'production') {
      console.info(`[DEV OTP] Tujuan=${purpose} Email=${to} Kode=${otp}`);
      return { delivered: true, mode: 'console_dev' };
    }
    fail(503, 'Layanan email verifikasi (SMTP Gmail) belum dikonfigurasi pada server.');
  }

  const transport = buildTransport();
  const from = process.env.SMTP_FROM || `AgroPlan <${process.env.SMTP_USER || 'no-reply@agroplan.local'}>`;

  await transport.sendMail({
    from,
    to,
    subject,
    text,
    html,
  });

  return { delivered: true, mode: _transportOverride ? 'test' : 'smtp' };
}

module.exports = {
  isSmtpConfigured,
  setMailTransportForTest,
  sendOtpEmail,
};
