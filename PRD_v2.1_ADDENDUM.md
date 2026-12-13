# Addendum PRD AgroPlan v2.1 (Keputusan Arsitektur & Kesiapan Produksi)

Dokumen ini memperbarui ketentuan pada `PRD_AgroPlan_v2.docx.pdf` agar selaras dengan implementasi final AgroPlan v2.1.

## 1. Pembaruan Arsitektur Utama (v2.0 → v2.1)
1. **Multi-Siklus Tanam Aktif per Lahan (Modul 1):**
   - Satu lahan pertanian dapat memiliki lebih dari satu siklus tanam berstatus `Berjalan` (mendukung tumpang sari / petak multi-komoditas).
   - Penyesuaian tanggal tanam hanya menghitung ulang jadwal otomatis ber-HST milik siklus yang diubah tanpa mengganggu siklus lain pada lahan yang sama.
2. **Autentikasi Terverifikasi: OTP Email + Google Sign-In + Manajemen Akun:**
   - Registrasi akun lokal wajib melewati verifikasi kode OTP 6 digit (`auth_otp`, migrasi `003_auth_verification.sql`).
   - Mendukung masuk cepat menggunakan Google ID Token (`GOOGLE_WEB_CLIENT_ID` & `GOOGLE_ANDROID_CLIENT_ID` proyek `agroplan-ffbea`).
   - Durasi token JWT default dinaikkan menjadi `7d` untuk kenyamanan petani mobile, dilengkapi **handler 401 global** di Flutter yang otomatis mengarahkan pengguna kembali ke `/login` saat sesi berakhir tanpa menghapus antrean data lokal di HP.
   - Menu **Profil Saya** kini mendukung **Ubah Profil**, **Ganti Kata Sandi**, dan **Hapus Akun Permanen** (beserta penghapusan foto terkait di server).
3. **Push Notification Berbasis Firebase Cloud Messaging (FCM) & FID:**
   - Notifikasi pengingat rencana tanam, kondisi lahan, dan jadwal perawatan dijalankan terpusat oleh scheduler backend (`node-cron` zona waktu `Asia/Jakarta`, migrasi `002_fcm_notifications.sql`).
   - Endpoint administratif `POST /api/notifikasi/trigger-scheduler` dilindungi header `X-Scheduler-Secret` (`SCHEDULER_SECRET`) dan otomatis diblokir pada `NODE_ENV=production` bila secret tidak dikonfigurasi.
4. **Mode Offline SQLite Terpadu, Cache Foto Lahan, & Feedback Pop-up:**
   - Cache baca lokal (`SqliteLahanCache`, `SqliteApiSnapshotStore`, dan `PhotoCacheService`) memastikan data serta **foto lahan/laporan** tetap tampil saat petani berada di area tanpa sinyal.
   - Antrean tulis SQLite (`OfflineOutbox` + tabel idempotensi `offline_operations` pada migrasi `004_offline_operations.sql`) menangani:
     - Tambah lahan baru beserta salinan foto lokal (`lahan_baru` → `POST /api/offline/lahan`)
     - Ubah metadata lahan (`lahan_edit` → `POST /api/offline/lahan/edit`)
     - Mulai siklus tanam baru (`siklus_baru` → `POST /api/offline/siklus`)
     - Tambah laporan kondisi beserta foto bukti (`laporan` → `POST /api/offline/laporan`)
     - Ubah status pelaksanaan perawatan (`jadwal` → `POST /api/offline/jadwal/status`)
     - Catat hasil panen & selesaikan siklus (`panen_baru` → `POST /api/offline/panen`)
   - Seluruh pemberitahuan mode offline dan konfirmasi input offline menggunakan dialog **pop-up** (`OfflineInfoDialog`) tanpa banner atas yang mengganggu tata letak layar.
   - Foto unggahan dari kamera/galeri dikompresi (`maxWidth: 1080`, `maxHeight: 1080`, `imageQuality: 78`) untuk menghemat kuota seluler dan ruang penyimpanan server.
   - Rekonsiliasi file foto yatim di server tersedia melalui `npm run photo:cleanup` (`--apply` untuk eksekusi penghapusan).

## 2. Daftar Periksa Deploy Produksi / Demo Online
- [ ] Salin `backend/.env.example` ke `backend/.env` dan lengkapi `DB_PASSWORD`, `JWT_SECRET`, `SMTP_USER`, `SMTP_PASS`, serta `SCHEDULER_SECRET`.
- [ ] Jalankan migrasi SQL secara berurutan pada MySQL target: `001_initial.sql`, `002_fcm_notifications.sql`, `003_auth_verification.sql`, `004_offline_operations.sql`, dan seed `001_referensi.sql`.
- [ ] Pastikan OAuth Consent Screen di Google Cloud Console berstatus **In Production (Published)**.
- [ ] Build APK produksi dengan URL HTTPS server:
  ```bash
  flutter build apk --release --dart-define=API_BASE_URL=https://domain-anda.com/api
  ```
