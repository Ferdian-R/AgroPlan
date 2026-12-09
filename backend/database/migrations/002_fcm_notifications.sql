-- Migrasi 002: Tabel Push Notification berbasis Firebase Cloud Messaging (FCM) & FID
-- Jalankan pada database agroplan_db setelah 001_initial.sql.

-- 9. Tabel Perangkat FCM (Firebase Installation ID / FID per akun pengguna)
CREATE TABLE IF NOT EXISTS perangkat_fcm (
  id_perangkat INT AUTO_INCREMENT PRIMARY KEY,
  id_pengguna INT NOT NULL,
  fid VARCHAR(255) NOT NULL UNIQUE,
  platform VARCHAR(30) DEFAULT 'android',
  app_version VARCHAR(30) NULL,
  is_active TINYINT(1) NOT NULL DEFAULT 1,
  last_seen_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  tanggal_dibuat TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  INDEX idx_perangkat_pengguna_aktif (id_pengguna, is_active),
  FOREIGN KEY (id_pengguna) REFERENCES pengguna(id_pengguna) ON DELETE CASCADE
) ENGINE=InnoDB;

-- 10. Tabel Riwayat & Deduplikasi Pengiriman Notifikasi FCM
CREATE TABLE IF NOT EXISTS riwayat_notifikasi (
  id_notifikasi INT AUTO_INCREMENT PRIMARY KEY,
  id_pengguna INT NOT NULL,
  fid VARCHAR(255) NULL,
  tipe_notifikasi ENUM('planting', 'condition_report', 'maintenance') NOT NULL,
  id_lahan INT NULL,
  id_siklus INT NULL,
  id_jadwal INT NULL,
  tanggal_target DATE NOT NULL,
  dedup_key VARCHAR(191) NOT NULL UNIQUE,
  judul VARCHAR(200) NOT NULL,
  isi TEXT NOT NULL,
  payload_json TEXT NOT NULL,
  status_pengiriman ENUM('pending', 'sent', 'failed', 'skipped') NOT NULL DEFAULT 'pending',
  fcm_message_id VARCHAR(255) NULL,
  error_message TEXT NULL,
  retry_count INT NOT NULL DEFAULT 0,
  last_attempt_at TIMESTAMP NULL,
  tanggal_dibuat TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  tanggal_diubah TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  INDEX idx_riwayat_pengguna (id_pengguna, tanggal_dibuat),
  INDEX idx_riwayat_retry (status_pengiriman, retry_count, tanggal_target),
  FOREIGN KEY (id_pengguna) REFERENCES pengguna(id_pengguna) ON DELETE CASCADE
) ENGINE=InnoDB;
