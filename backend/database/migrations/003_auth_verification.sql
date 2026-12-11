-- Migrasi 003: Verifikasi Email OTP, Reset Kata Sandi, dan Google Sign-In
-- Jalankan pada database agroplan_db setelah 001_initial.sql & 002_fcm_notifications.sql.

ALTER TABLE pengguna
  ADD COLUMN auth_provider ENUM('local', 'google') NOT NULL DEFAULT 'local' AFTER nomor_hp,
  ADD COLUMN google_sub VARCHAR(255) NULL AFTER auth_provider,
  ADD COLUMN email_verified TINYINT(1) NOT NULL DEFAULT 0 AFTER google_sub,
  ADD UNIQUE INDEX idx_pengguna_google_sub (google_sub);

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
) ENGINE=InnoDB;
