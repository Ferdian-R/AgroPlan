-- Jalankan hanya setelah backup dan pengujian migrasi pada database salinan.
-- Menyimpan hasil operasi sinkronisasi agar retry tidak menerapkan perubahan dua kali.
CREATE TABLE IF NOT EXISTS offline_operations (
  id_pengguna INT NOT NULL,
  operation_id CHAR(36) NOT NULL,
  payload_hash CHAR(64) NOT NULL,
  result_json JSON NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id_pengguna, operation_id),
  FOREIGN KEY (id_pengguna) REFERENCES pengguna(id_pengguna) ON DELETE CASCADE
) ENGINE=InnoDB;
