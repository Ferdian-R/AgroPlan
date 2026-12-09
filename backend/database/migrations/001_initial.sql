-- Database Schema untuk AgroPlan Mobile (Sesuai PRD v2.0 Bagian 2.5)
-- Database: MySQL

-- 1. Tabel Pengguna (Auth & Akun Petani)
CREATE TABLE IF NOT EXISTS pengguna (
  id_pengguna INT AUTO_INCREMENT PRIMARY KEY,
  nama VARCHAR(100) NOT NULL,
  email VARCHAR(100) NOT NULL UNIQUE,
  password VARCHAR(255) NOT NULL,
  nomor_hp VARCHAR(20) NULL,
  foto_profil VARCHAR(255) NULL,
  tanggal_dibuat TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  tanggal_diubah TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB;

-- 2. Tabel Lahan Pertanian (Modul 1: FR-01 s.d FR-04)
CREATE TABLE IF NOT EXISTS lahan (
  id_lahan INT AUTO_INCREMENT PRIMARY KEY,
  id_pengguna INT NOT NULL,
  nama_lahan VARCHAR(100) NOT NULL,
  lokasi VARCHAR(200) NOT NULL,
  luas_lahan DECIMAL(8, 2) NOT NULL, -- dalam hektare (ha)
  jenis_tanah VARCHAR(50) DEFAULT 'Aluvial',
  komoditas_utama VARCHAR(50) DEFAULT 'Padi',
  deskripsi TEXT NULL,
  foto_lahan VARCHAR(255) NULL,
  tanggal_dibuat TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  tanggal_diubah TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  FOREIGN KEY (id_pengguna) REFERENCES pengguna(id_pengguna) ON DELETE CASCADE
) ENGINE=InnoDB;

-- 3. Tabel Referensi Komoditas & Produktivitas Resmi PRD Tabel 2.5.2
CREATE TABLE IF NOT EXISTS referensi_komoditas (
  id_komoditas INT AUTO_INCREMENT PRIMARY KEY,
  nama_komoditas VARCHAR(50) NOT NULL UNIQUE,
  produktivitas_referensi DECIMAL(8, 3) NOT NULL, -- ton/ha
  wilayah_acuan VARCHAR(100) NOT NULL,
  sumber_data VARCHAR(100) DEFAULT 'BPS & Kementan',
  status_verifikasi VARCHAR(100) DEFAULT 'Referensi awal, perlu diverifikasi'
) ENGINE=InnoDB;

-- 4. Tabel Template Jadwal Perawatan Resmi PRD Tabel 2.5.3
CREATE TABLE IF NOT EXISTS template_jadwal (
  id_template INT AUTO_INCREMENT PRIMARY KEY,
  id_komoditas INT NOT NULL,
  nama_kegiatan VARCHAR(100) NOT NULL,
  rentang_hst VARCHAR(100) NOT NULL,
  hst_pengingat INT NOT NULL, -- Hari Setelah Tanam
  sumber VARCHAR(50) NOT NULL,
  FOREIGN KEY (id_komoditas) REFERENCES referensi_komoditas(id_komoditas) ON DELETE CASCADE
) ENGINE=InnoDB;

-- 5. Tabel Siklus Tanam (Modul 1: FR-05 & FR-06)
CREATE TABLE IF NOT EXISTS siklus_tanam (
  id_siklus INT AUTO_INCREMENT PRIMARY KEY,
  id_lahan INT NOT NULL,
  komoditas VARCHAR(50) NOT NULL,
  tanggal_rencana_tanam DATE NOT NULL,
  tanggal_tanam_aktual DATE NULL,
  status_siklus ENUM('Berjalan', 'Selesai') DEFAULT 'Berjalan',
  catatan TEXT NULL,
  tanggal_dibuat TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  tanggal_diubah TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  FOREIGN KEY (id_lahan) REFERENCES lahan(id_lahan) ON DELETE CASCADE
) ENGINE=InnoDB;

-- 6. Tabel Laporan Kondisi Lahan (Modul 2: FR-07 s.d FR-11)
CREATE TABLE IF NOT EXISTS laporan_kondisi (
  id_laporan INT AUTO_INCREMENT PRIMARY KEY,
  id_siklus INT NOT NULL,
  id_lahan INT NOT NULL,
  tanggal_lapor DATE NOT NULL,
  jenis_kondisi VARCHAR(50) NOT NULL, -- Normal, Kekeringan, Banjir, Hama, Lainnya
  tingkat_keparahan VARCHAR(50) NOT NULL, -- Rendah, Sedang, Tinggi
  catatan TEXT NOT NULL,
  foto_url VARCHAR(255) NULL,
  tanggal_dibuat TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (id_siklus) REFERENCES siklus_tanam(id_siklus) ON DELETE CASCADE,
  FOREIGN KEY (id_lahan) REFERENCES lahan(id_lahan) ON DELETE CASCADE
) ENGINE=InnoDB;

-- 7. Tabel Jadwal Perawatan (Modul 3: FR-13 s.d FR-15, FR-19)
CREATE TABLE IF NOT EXISTS jadwal_perawatan (
  id_jadwal INT AUTO_INCREMENT PRIMARY KEY,
  id_siklus INT NOT NULL,
  id_lahan INT NOT NULL,
  id_template INT NULL,
  nama_kegiatan VARCHAR(100) NOT NULL,
  jenis_perawatan VARCHAR(100) NOT NULL,
  tanggal_pelaksanaan DATE NOT NULL,
  status_pelaksanaan ENUM('Belum', 'Selesai', 'Ditunda') DEFAULT 'Belum',
  tanggal_ditunda DATE NULL,
  waktu_sumber VARCHAR(100) NULL,
  hst_pengingat INT NULL,
  catatan TEXT NULL,
  tanggal_dibuat TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  tanggal_diubah TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  FOREIGN KEY (id_siklus) REFERENCES siklus_tanam(id_siklus) ON DELETE CASCADE,
  FOREIGN KEY (id_lahan) REFERENCES lahan(id_lahan) ON DELETE CASCADE,
  FOREIGN KEY (id_template) REFERENCES template_jadwal(id_template) ON DELETE SET NULL
) ENGINE=InnoDB;

-- 8. Tabel Riwayat Panen (Modul 3: FR-17 & FR-18)
CREATE TABLE IF NOT EXISTS riwayat_panen (
  id_panen INT AUTO_INCREMENT PRIMARY KEY,
  id_siklus INT NOT NULL,
  id_lahan INT NOT NULL,
  nama_lahan VARCHAR(100) NOT NULL,
  komoditas VARCHAR(50) NOT NULL,
  luas_lahan DECIMAL(8, 2) NOT NULL,
  tanggal_panen DATE NOT NULL,
  jumlah_hasil_ton DECIMAL(8, 3) NOT NULL, -- ton aktual
  estimasi_hasil_ton DECIMAL(8, 3) NOT NULL, -- luas * produktivitas
  catatan TEXT NULL,
  tanggal_dibuat TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (id_siklus) REFERENCES siklus_tanam(id_siklus) ON DELETE CASCADE,
  FOREIGN KEY (id_lahan) REFERENCES lahan(id_lahan) ON DELETE CASCADE
) ENGINE=InnoDB;

