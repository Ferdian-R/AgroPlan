# Persiapan uji deployment Railway

Persiapan ini belum membuktikan deployment siap digunakan. Uji dahulu pada
proyek dan database baru. Simpan backup database serta foto lokal sebelum
memutuskan migrasi data pengguna.

Lingkungan uji yang dibuat saat ini: proyek `AgroPlan-Uji`, service
`agroplan-api`, MySQL baru, dan bucket privat `agroplan-uji-foto`. Endpoint
uji: `https://agroplan-api-production-5f2eefe8.up.railway.app/api/health`.
Lingkungan ini menggunakan trial; pantau kredit, tanggal kedaluwarsa, serta
aturan retensi sebelum menyimpan data penting. Proyek uji ini tidak berisi
salinan database atau foto lokal.

## Layanan dan konfigurasi

- Hubungkan root service backend ke direktori `backend`. Atur start command
  `npm start` dan health check `/api/health` pada pengaturan service. Railway
  sedang menghentikan dukungan `railway.json`/`railway.toml`; hindari membuat
  konfigurasi baru yang bergantung pada format itu. Health check ini
  hanya memeriksa proses API, bukan koneksi database secara berkelanjutan.
- Buat MySQL baru dan hubungkan `DB_HOST`, `DB_PORT`, `DB_USER`, `DB_PASSWORD`,
  dan `DB_NAME` melalui variable references Railway. Tetapkan `JWT_SECRET`
  acak minimal 32 byte, `NODE_ENV=production`, `TZ=Asia/Jakarta`, dan
  `TRUST_PROXY` sesuai konfigurasi jaringan deployment yang telah diverifikasi.
- Gunakan private bucket Railway dan variable references untuk `S3_BUCKET`,
  `S3_ENDPOINT`, `S3_REGION`, `S3_ACCESS_KEY_ID`, dan `S3_SECRET_ACCESS_KEY`.
  Tetapkan `PHOTO_STORAGE=s3`. Bucket harus tetap privat; endpoint foto API
  memeriksa kepemilikan sebelum mengirim isi foto. Penyimpanan default lokal
  tetap tersedia untuk development. Jangan mengirim file secret ke Git.
- Untuk Firebase Admin gunakan secret `FIREBASE_SERVICE_ACCOUNT_JSON` pada
  environment service, dengan kredensial untuk proyek Firebase yang cocok.
  Jangan mencatat isinya di log. Siapkan juga konfigurasi SMTP yang valid bila
  registrasi OTP dan reset sandi diperlukan.
- Pada database Railway **baru**, tinjau skema lalu jalankan migrasi dari
  lingkungan yang dapat mengakses database tersebut. `DB_SKIP_CREATE=true`
  menggunakan database yang sudah disediakan tanpa mencoba CREATE DATABASE;
  `DB_SSL=true` menggunakan TLS. Jangan gunakan skrip pada database tim
  sebelum backup, peninjauan, dan persetujuan pengguna.
- Data file pada bucket tidak otomatis diisi dari folder `uploads` lokal.
  Jangan mengubah PHOTO_STORAGE pada lingkungan berisi data nyata sebelum
  migrasi foto dilakukan dan divalidasi. Skrip `photo:cleanup` dan
  `photo:migrate` yang ada hanya berlaku untuk file lokal, bukan bucket S3.

## Android dan offline

Build debug menggunakan `flutter build apk --debug --dart-define=API_BASE_URL=https://<domain>/api`.
Jangan uninstall atau hapus data untuk pengujian pembaruan. Pastikan application
ID dan sertifikat sama. Build rilis memerlukan penandatanganan rilis tersendiri.
Antrean offline dipisahkan berdasarkan akun dan alamat server: antrean server
lokal tidak boleh otomatis dikirim ke server online. Simpan data dan antrean
lama sampai ada rencana migrasi yang aman.

## Pengingat, backup, dan pembaruan

Railway Free dapat menidurkan service; node-cron di dalam proses tidak menjamin
pengingat otomatis berjalan saat service tidur. Tes FCM dari Firebase Console
tidak membuktikan scheduler berjalan. Periksa ketentuan Free dan Trial terbaru,
jatah pemakaian, serta retensi volume sebelum menggunakan data penting.
Jalankan backup database dan bucket secara terpisah dan uji pemulihannya.

Sebelum pembaruan: uji perubahan pada lingkungan terisolasi, backup database
dan foto, pastikan kompatibilitas API dengan aplikasi lama dan antrean offline,
lalu deploy. Migrasi database harus ditinjau dan diuji dahulu; rollback kode
tidak otomatis mengembalikan perubahan database. Lihat log service Railway,
uji `/api/health`, lalu uji autentikasi, foto, dan sinkronisasi dengan akun uji.

Deployment awal menggunakan Railway CLI dengan paket terpisah yang hanya berisi
`src`, `database`, `scripts`, `package.json`, dan `package-lock.json`. Periksa
isinya sebelum setiap upload, dan jangan sertakan `.env`, `uploads`, atau file
service account. Perubahan lokal yang belum di-commit sudah termasuk dalam paket
uji awal; tidak ada push GitHub otomatis. Migrasi awal pada database uji sudah
dijalankan dan pre-deploy migration telah dinonaktifkan setelahnya.
