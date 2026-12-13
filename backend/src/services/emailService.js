const nodemailer = require('nodemailer');
const { fail } = require('../middleware/errors');

let _transportOverride = null;

function setMailTransportForTest(transport) {
  _transportOverride = transport;
}

function isSmtpConfigured() {
  return Boolean(
    process.env.RESEND_API_KEY ||
      process.env.BREVO_API_KEY ||
      (process.env.SMTP_USER && process.env.SMTP_PASS)
  );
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
    connectionTimeout: 10000,
    greetingTimeout: 10000,
    socketTimeout: 10000,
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

  if (!_transportOverride && process.env.RESEND_API_KEY) {
    const fromAddr = process.env.SMTP_FROM || 'AgroPlan <onboarding@resend.dev>';
    const r = await fetch('https://api.resend.com/emails', {
      method: 'POST',
      signal: AbortSignal.timeout(10000),
      headers: {
        Authorization: `Bearer ${process.env.RESEND_API_KEY}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({ from: fromAddr, to: [to], subject, html, text }),
    }).catch(() => fail(503, 'Layanan email belum dapat dihubungi. Silakan coba lagi nanti.'));
    if (!r.ok) {
      console.error(`Layanan email Resend menolak permintaan (HTTP ${r.status}).`);
      fail(503, 'Kode verifikasi belum dapat dikirim. Silakan coba lagi nanti.');
    }
    return { delivered: true, mode: 'resend_https' };
  }

  if (!_transportOverride && process.env.BREVO_API_KEY) {
    const senderEmail = process.env.SMTP_USER || 'no-reply@agroplan.app';
    const r = await fetch('https://api.brevo.com/v3/smtp/email', {
      method: 'POST',
      signal: AbortSignal.timeout(10000),
      headers: {
        'api-key': process.env.BREVO_API_KEY,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        sender: { name: 'AgroPlan', email: senderEmail },
        to: [{ email: to }],
        subject,
        htmlContent: html,
        textContent: text,
      }),
    }).catch(() => fail(503, 'Layanan email belum dapat dihubungi. Silakan coba lagi nanti.'));
    if (!r.ok) {
      console.error(`Layanan email Brevo menolak permintaan (HTTP ${r.status}).`);
      fail(503, 'Kode verifikasi belum dapat dikirim. Silakan coba lagi nanti.');
    }
    return { delivered: true, mode: 'brevo_https' };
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
