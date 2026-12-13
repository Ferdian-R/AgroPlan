# AgroPlan API

API Express/MySQL untuk AgroPlan. Integrasi Flutter dengan kontrak token sedang dikerjakan dan belum diverifikasi seluruhnya; jangan menganggap seluruh alur siap digunakan. Ini belum siap produksi.

## Sinkronisasi offline

### Cadangan dan migrasi lokal (13 Desember 2026)

Migrasi 004 diterapkan pada database lokal `agroplan_baru` setelah cadangan
`backend/.local-backups/agroplan_baru_2026-12-13T06-30-40-971Z.sql` dipulihkan
ke instance MariaDB terisolasi. Jumlah baris tabel lama sesuai sebelum dan
sesudah migrasi. Direktori cadangan diabaikan Git dan file dibatasi untuk akun
pengguna, administrator, SYSTEM, dan akun sandbox. Cadangan database tidak
termasuk direktori foto `backend/uploads/`; foto harus dicadangkan terpisah.

Untuk menguji pemulihan, buat database kosong terisolasi dan impor file SQL
tersebut melalui klien MySQL/MariaDB atau phpMyAdmin, lalu bandingkan jumlah
data dan hubungan tabel. Jangan impor ke database aktif tanpa rencana pemulihan
dan cadangan baru, karena isi cadangan adalah kondisi sebelum migrasi. Cadangan
berisi data pribadi dan harus disimpan secara aman.

Pembuatan laporan dan perubahan status jadwal telah dihubungkan ke antrean
Flutter, tetapi belum diuji menyeluruh di HP dan belum siap dinyatakan rilis.
Endpoint percobaan
`POST /api/offline/lahan/edit` baru menangani perubahan nama, lokasi, dan luas
lahan yang sudah ada. Request memerlukan Bearer token, `operation_id` UUID v4,
`id_lahan`, dan objek `sebelum` serta `perubahan`, masing-masing berisi
`nama_lahan`, `lokasi`, dan `luas_lahan`. Foto dan bidang lain tidak diubah.

Dalam satu transaksi, server mengunci operasi dan lahan, memeriksa kepemilikan
serta nilai sebelumnya, lalu menyimpan hasil. ID yang sama dengan isi yang sama
mengembalikan hasil awal; ID yang sama dengan isi lain atau data yang berubah
di server ditolak dengan 409. Perubahan pada kolom lain tidak dianggap konflik.
Hasil yang dikembalikan saat retry merupakan hasil operasi awal, bukan jaminan
bahwa lahan masih memiliki nilai tersebut saat ini.

Endpoint memerlukan migrasi `database/migrations/004_offline_operations.sql`.
Migrasi ini belum dijalankan pada database pengguna; uji dan siapkan backup
sebelum penerapan. Operasi tersimpan sampai akun dihapus: perlu ditetapkan
kebijakan retensi yang mempertahankan jaminan retry sebelum digunakan luas.
Endpoint edit lahan ini belum digunakan oleh Flutter. Operasi lain selain
laporan baru dan status jadwal tetap membutuhkan koneksi.

Endpoint percobaan `POST /api/offline/jadwal/status` juga tersedia untuk status
jadwal yang sudah ada, dengan `operation_id` UUID v4, `id_jadwal`, `sebelum`
(status, tanggal tunda dan tanggal pelaksanaan) serta `perubahan` (status dan
tanggal tunda jika ditunda). Server membandingkan status dan tanggal dengan
data saat ini serta mengembalikan 409 jika berbeda. Flutter mempertahankan
perubahan di antrean dan menampilkan konflik tanpa menimpa server otomatis.

Endpoint percobaan `POST /api/offline/laporan` menerima multipart `foto` opsional,
`operation_id` UUID v4, `id_lahan`, `id_siklus`, `tanggal_lapor`,
`jenis_kondisi`, `tingkat_keparahan`, dan `catatan`. Server memeriksa kepemilikan
dan siklus aktif serta menyimpan hasil dengan ID operasi agar retry identik tidak
membuat laporan kedua. Jika hasil commit tidak pasti, foto yang sudah ditulis
dibiarkan agar tidak menghapus foto laporan yang mungkin tersimpan; file yatim
memerlukan rekonsiliasi. Endpoint laporan dan jadwal telah diuji menggunakan
API dan MySQL terisolasi; alur penuh di perangkat masih perlu diuji.

## Persiapan lokal

Butuh Node.js 24 LTS, npm dan MySQL 8.0/8.4. Dari folder `backend`, jalankan `npm install`, salin `.env.example` ke `.env`, lalu isi koneksi database. Isi `JWT_SECRET` dengan minimal 32 byte acak; buat nilai dengan `node -e "console.log(require('crypto').randomBytes(48).toString('base64'))"`. Jangan commit `.env`. Sesuaikan `JWT_EXPIRES_IN`; default 12 jam. Server memeriksa database ketika startup. `GET /api/health` hanya memeriksa proses API, bukan koneksi database.

### Database baru

Buat database kosong secara eksplisit dengan charset `utf8mb4`, misalnya `CREATE DATABASE agroplan_db CHARACTER SET utf8mb4;`. Pilih database tersebut dan jalankan berurutan `database/migrations/001_initial.sql`, `002_fcm_notifications.sql`, `003_auth_verification.sql`, lalu `database/seeds/001_referensi.sql` melalui klien MySQL. Pastikan nama database yang dipilih benar sebelum menjalankan SQL. Seed tidak membuat akun. Seed dapat diulang secara berurutan: komoditas yang sudah ada tidak ditimpa dan template dengan nama/komoditas yang sama dilewati. Seed belum aman dijalankan bersamaan tanpa unique constraint.

### Database lama

**Jangan jalankan skema baru pada database yang sudah dipakai tanpa audit dan backup yang telah diuji pemulihannya.** `001_initial.sql` adalah baseline `CREATE TABLE IF NOT EXISTS`, bukan migrasi perubahan struktur untuk database lama. Skema lama yang tersedia menggunakan delapan tabel yang sama; audit skema dan data salinan terlebih dahulu, jangan menganggap `IF NOT EXISTS` memperbarui tabel yang sudah ada. Jalankan `npm run audit:legacy` dengan DB_NAME eksplisit untuk menghitung password berformat lama, foto lama, relasi tak cocok, dan template duplikat; audit hanya membaca dan tidak mengeluarkan password. Pencocokan format bcrypt bukan bukti hash atau password valid.

Password plaintext dan hash demo lama tidak diubah otomatis; login hanya memverifikasi bcrypt. Setelah identitas pemilik akun diverifikasi secara terpisah, administrator dapat menjalankan `npm run password:reset -- ID_PENGGUNA` pada terminal interaktif; sandi dimasukkan tanpa echo, diminta dua kali, lalu di-hash. Tool ini sengaja mengubah akun yang dipilih dan tidak pernah dijalankan otomatis. Untuk foto lama dengan format `/uploads/foto-<angka>-<angka>.<ekstensi>`, `npm run photo:migrate -- ID_LAPORAN` memvalidasi dan menyalin file ke nama aman, memperbarui satu record dalam transaksi, dan mempertahankan file lama. Jalankan hanya setelah backup dan audit di salinan; format lama lain perlu penanganan manual. Jangan mencocokkan plaintext atau memakai sandi demo sebagai mekanisme autentikasi.

Prosedur persiapan migrasi pada **salinan**, bukan database tim:

1. Buat backup database dan direktori foto, lalu uji pemulihannya pada instance terisolasi. Catat versi MySQL dan skema sumber; lindungi backup karena berisi data pribadi.
2. Buat database kosong lain dengan baseline dan seed sebagai pembanding. Bandingkan tabel, tipe kolom, indeks, constraint, dan jumlah data salinan lama dengan baseline; `IF NOT EXISTS` tidak memperbaiki struktur yang berbeda.
3. Arahkan konfigurasi audit secara eksplisit ke salinan, jalankan `npm run audit:legacy`, dan simpan hanya ringkasan jumlahnya. Selidiki relasi tidak cocok dan template duplikat sebelum melakukan perubahan. Tidak ada perbaikan otomatis untuk kasus tersebut.
4. Untuk akun lama, verifikasi identitas di luar sistem dan gunakan reset terpilih bila diperlukan. Uji migrasi foto terpilih lalu periksa akses foto dengan token pemilik. Foto dengan pola yang tidak dikenal harus ditangani manual tanpa menghapus sumbernya.
5. Uji autentikasi, jumlah data, kepemilikan, hubungan siklus, jadwal, laporan, foto dan panen pada salinan. Jika skema berbeda, rancang dan uji migrasi spesifik dahulu; skrip migrasi umum untuk semua variasi skema lama belum tersedia. Pindah ke database tim hanya setelah hasil salinan dan rencana pemulihan disetujui tim.

Jalankan `npm run dev` atau `npm start`. `npm test` menjalankan tes Node dengan service/database tiruan; tes integrasi MySQL dilewati secara default. Tes integrasi `tests/mysql.integration.test.js` hanya boleh dijalankan pada instance MySQL terisolasi di `127.0.0.1:33361`, dengan root tanpa password dan `AGROPLAN_ISOLATED_MYSQL_TEST=1`, `DB_HOST=127.0.0.1`, `DB_PORT=33361`, dan `DB_NAME` tidak diset. Tes membuat database baru bernama acak dan tidak menghapusnya; jangan jalankan terhadap instance pengguna. Tes ini sudah dijalankan pada instance terpisah, bukan database development.

Contoh PowerShell setelah instance tes terisolasi disiapkan, dari folder `backend`:

```powershell
npm.cmd test
$env:AGROPLAN_ISOLATED_MYSQL_TEST = '1'
$env:DB_HOST = '127.0.0.1'
$env:DB_PORT = '33361'
Remove-Item Env:DB_NAME -ErrorAction SilentlyContinue
node --test tests/mysql.integration.test.js
```

Variabel tersebut hanya berlaku untuk sesi terminal saat ini. Jangan mengarahkan port 33361 ke database anggota tim; tes membuat data dan trigger serta memodifikasi database uji. Instance tes harus menggunakan direktori data terpisah. Pemeriksaan dependensi dapat dijalankan dengan `npm audit --omit=dev` dan membutuhkan akses registry npm.

## Struktur backend aktif

`src/routes/api.js` memetakan endpoint dan middleware; `middleware/` menangani token, batas upload, serta error. `controllers/apiController.js` menerjemahkan request dan response, `services/` memvalidasi input dan menjalankan aturan bisnis, `repositories/*Queries.js` menyimpan SQL berparameter, dan `repositories/store.js` mengelola query serta transaksi melalui satu koneksi. `config/` memuat koneksi database. `database/` menyimpan baseline dan seed; `scripts/` berisi utilitas audit dan penanganan data lama. File route/controller lama tidak didaftarkan oleh `app.js` dan tidak boleh digunakan sebagai API aktif.

## Kontrak API

Respons JSON umumnya `{ "success": true, "message": "...", "data": ... }`; error `{ "success": false, "message": "..." }`. Kode: 400 input tidak valid, 401 token/login tidak valid, 404 data tidak ditemukan atau bukan milik pengguna, 409 konflik, 413 foto terlalu besar, 500 kesalahan server. Data lain milik pengguna disembunyikan sebagai 404.

| Metode | Endpoint | Autentikasi | Input utama |
|---|---|---|---|
| GET | `/api/health` | Tidak | - |
| POST | `/api/auth/register` | Tidak | `nama`, `email`, `password`, opsional `nomor_hp` |
| POST | `/api/auth/login` | Tidak | `email`, `password` |
| GET | `/api/auth/me` | Bearer | - |
| GET/POST | `/api/lahan` | Bearer | POST: `nama_lahan`, `lokasi`, `luas_lahan` (ha) |
| GET/PUT/DELETE | `/api/lahan/:id` | Bearer | PUT: kolom lahan yang diubah |
| GET/POST | `/api/siklus` | Bearer | GET: opsional `id_lahan`, `status`; POST: `id_lahan`, `komoditas`, `tanggal_rencana_tanam`, opsional `tanggal_tanam_aktual`, `catatan` |
| PUT | `/api/siklus/:id/selesai` | Bearer | - |
| PUT | `/api/siklus/:id/tanggal-tanam` | Bearer | `tanggal_tanam_baru` |
| GET/POST | `/api/laporan` | Bearer | GET: opsional `id_lahan`, `id_siklus`; POST: `id_lahan`, `id_siklus`, `tanggal_lapor`, `jenis_kondisi`, `tingkat_keparahan`, `catatan`, opsional `foto` |
| GET | `/api/laporan/:id` | Bearer | Detail laporan milik pengguna |
| PUT/DELETE | `/api/laporan/:id` | Bearer | PUT: field yang diubah, opsional `foto` atau `hapus_foto=true` |
| GET | `/api/laporan/:id/foto` | Bearer | - |
| GET/POST | `/api/jadwal` | Bearer | GET: opsional `id_lahan`, `id_siklus`, `status`; POST: `id_lahan`, `id_siklus`, `nama_kegiatan`, `tanggal_pelaksanaan` |
| PUT | `/api/jadwal/:id/status` | Bearer | `status_pelaksanaan`: `Belum`, `Selesai`, `Ditunda`; untuk Ditunda kirim `tanggal_ditunda` |
| GET/PUT/DELETE | `/api/jadwal/:id` | Bearer | GET detail; PUT: nama, jenis, tanggal atau catatan |
| GET | `/api/jadwal/estimasi` | Bearer | - |
| GET/POST | `/api/panen` | Bearer | POST: `id_lahan`, `id_siklus`, `tanggal_panen`, `jumlah_hasil_ton`, opsional `catatan` |
| GET | `/api/panen/:id` | Bearer | Detail panen |
| PUT | `/api/auth/profile` | Bearer | Ubah `nama` dan `nomor_hp` akun aktif |
| PUT | `/api/auth/change-password` | Bearer | `current_password`, `new_password` |
| DELETE | `/api/auth/account` | Bearer | Hapus akun permanen (`password` untuk akun lokal, `confirm: "HAPUS"` untuk akun Google) |
| POST | `/api/offline/lahan` | Bearer | Multipart idempoten (`operation_id`) untuk tambah lahan + foto offline |
| POST | `/api/offline/lahan/edit` | Bearer | JSON idempoten (`operation_id`) untuk ubah metadata lahan offline |
| POST | `/api/offline/siklus` | Bearer | JSON idempoten (`operation_id`) untuk mulai siklus tanam + jadwal otomatis offline |
| POST | `/api/offline/jadwal/status` | Bearer | JSON idempoten (`operation_id`) untuk ubah status jadwal offline |
| POST | `/api/offline/laporan` | Bearer | Multipart idempoten (`operation_id`) untuk tambah laporan kondisi + foto offline |
| POST | `/api/offline/panen` | Bearer | JSON idempoten (`operation_id`) untuk catat panen + selesaikan siklus offline |

Contoh registrasi: `POST /api/auth/register` dengan JSON `{"nama":"Petani","email":"petani@example.com","password":"contohsandi123"}`. Registrasi memulai verifikasi email melalui OTP; verifikasi dilakukan melalui `/api/auth/verify-email` sebelum pengguna masuk. Login menerima email dan password. Gunakan `Authorization: Bearer <token>` pada seluruh endpoint terproteksi. Password pendaftaran minimal 8 karakter, maksimal 72 byte UTF-8. Lihat `src/routes/api.js` untuk endpoint autentikasi lain.

Tanggal dalam format `YYYY-MM-DD`. Estimasi = luas ha × produktivitas ton/ha, hasil ton. Keputusan tim: nilai referensi awal boleh ditampilkan dengan label **“Estimasi awal — data produktivitas belum diverifikasi.”** Tampilan juga perlu menyertakan rumus, satuan, wilayah acuan, dan sumber. Endpoint mengembalikan `status_verifikasi`, `wilayah_acuan`, dan `sumber_data`; integrasi Flutter harus menampilkannya sesuai status data. Panen menghitung estimasi dari data server, bukan angka yang diberikan klien. Keputusan ini menggantikan ketentuan PRD lama yang tidak menampilkan angka sebelum referensi tervalidasi; dokumen PRD perlu diperbarui.

Luas harus positif, maksimum 999999.99 ha dan maksimal dua angka desimal; hasil panen positif, maksimum 99999.999 ton dan maksimal tiga angka desimal. Bila estimasi yang disimpan dalam riwayat melebihi 99999.999 ton, pencatatan panen ditolak dengan 409. Tanggal siklus yang sudah selesai tidak dapat diubah. Ketika tanggal siklus berjalan diubah, tanggal rencana dan aktual keduanya diisi tanggal baru: jadwal otomatis ber-HST yang `Belum` dihitung ulang; yang `Ditunda` dihitung ulang, dikembalikan ke `Belum`, dan tanggal tundanya dikosongkan. Jadwal `Selesai` serta jadwal manual tanpa HST tetap. Penyesuaian hanya berlaku untuk siklus yang diubah, termasuk jika lahan memiliki siklus aktif lain. Aturan ini telah disetujui untuk dicatat pada pembaruan PRD.

Flutter menampilkan konfirmasi sebelum tanggal tanam diubah, termasuk penjelasan tentang jadwal otomatis yang ditunda. Tanggal yang tidak berubah tidak memicu penyesuaian jadwal.

## Foto dan integrasi Flutter

Foto lahan menggunakan multipart field `foto` pada `POST /api/lahan` dan `PUT /api/lahan/:id`. Foto dapat dihapus lewat `hapus_foto=true` pada PUT, dan hanya pemilik dapat mengaksesnya melalui `GET /api/lahan/:id/foto` dengan Bearer token. Database harus memiliki kolom `lahan.foto_lahan` seperti pada baseline `001_initial.sql`; bila menggunakan skema lama, audit dan backup sebelum melakukan migrasi. File disimpan pada direktori uploads yang harus persisten. Foto yang sebelumnya dipilih tetapi tidak dikirim ke server perlu dipilih ulang.

Upload menggunakan `multipart/form-data` field `foto`, maksimum 5 MB, JPEG/PNG/WebP dengan pemeriksaan signature dan tipe. File disimpan lokal dengan nama acak. Ambil melalui `GET /api/laporan/:id/foto` memakai token; `/uploads` tidak lagi publik. Penggantian/penghapusan laporan dan penghapusan lahan mencoba membersihkan foto baru setelah transaksi; apabila penghapusan file gagal, operasi database tetap berhasil, kesalahan dicatat di server, dan file yatim memerlukan rekonsiliasi manual. File lama yang tidak mengikuti pola nama baru memerlukan audit/pembersihan manual. Server dengan banyak instance atau penyimpanan sementara membutuhkan volume persisten atau object storage serta kebijakan backup.

Flutter mengirim token dan mengambil foto terproteksi; form laporan meminta siklus dan keparahan. Sesi disimpan melalui `session_storage.dart` untuk dipulihkan saat aplikasi dibuka kembali. Perilaku pemulihan sesi, pergantian akun, dan notifikasi tetap perlu diuji pada perangkat. Di Android emulator, `10.0.2.2` menunjuk host; HP fisik dapat memakai `--dart-define=API_BASE_URL=http://IP_KOMPUTER:3000/api`. Gunakan HTTPS untuk server online.

## Keputusan dan batasan

- Keputusan produk: satu lahan boleh memiliki beberapa siklus aktif. Pembuatan siklus baru tidak ditolak hanya karena siklus lain masih berjalan; keputusan ini berbeda dari uraian alternatif pada PRD halaman 5, yang perlu diperbarui oleh tim.
- PRD lama menyatakan Firebase tidak digunakan. Keputusan arsitektur terbaru telah memigrasikan sistem notifikasi AgroPlan ke **Firebase Cloud Messaging (FCM)** berbasis **Firebase Installation ID (FID)** dengan Firebase Admin SDK dan scheduler `node-cron` (`Asia/Jakarta`). Jalankan `database/migrations/002_fcm_notifications.sql` untuk tabel `perangkat_fcm` dan `riwayat_notifikasi`, serta endpoint terproteksi JWT di `/api/notifikasi/*` (`register-device`, `unregister-device`, `riwayat`, `status`, `trigger-scheduler`, `send-test`). Endpoint `POST /api/notifikasi/trigger-scheduler` wajib menyertakan header `X-Scheduler-Secret` apabila `SCHEDULER_SECRET` disetel (dan otomatis dinonaktifkan di `NODE_ENV=production` bila `SCHEDULER_SECRET` kosong).
- Pembersihan foto yatim (`uploads/`) dapat dijalankan lewat `npm run photo:cleanup` (mode dry-run) atau `npm run photo:cleanup -- --apply` untuk menghapus file foto berumur > 15 menit yang tidak direferensikan oleh `lahan`, `laporan_kondisi`, maupun `offline_operations`.
- `001_initial.sql` bukan migrasi struktural data lama. Audit, reset password terpilih, dan migrasi foto terpilih hanya alat bantu; skema atau data lama yang tidak sesuai perlu ditangani pada salinan dan diverifikasi sebelum disepakati untuk database tim.
- Tes MySQL terisolasi mencakup dua akun, lahan, siklus, jadwal, laporan, foto, audit data lama dan migrasi foto lama, rollback saat membuat siklus, mengubah tanggal, dan mencatat panen, seed berulang, dan panen bersamaan. Kegagalan filesystem sebelum menyimpan dan kesalahan database diuji dengan tiruan. Penghapusan file setelah commit, kegagalan filesystem lainnya, dan seluruh skenario konkurensi belum diuji secara lengkap.
- Router aktif `src/routes/api.js` menggunakan `controllers/apiController.js`, `controllers/notifikasiController.js`, services, pernyataan SQL pada `repositories/*Queries.js`, dan adapter transaksi `repositories/store.js`. File controller dan routes lama yang tidak terpakai telah dibersihkan. Seed `database/seeds/001_referensi.sql` telah diselaraskan penuh dengan 6 komoditas dan 36 kegiatan template pada PRD Tabel 2.5.3.
- Login dan registrasi memiliki rate limit per proses untuk pengembangan lokal; penggunaan di beberapa instance membutuhkan penyimpanan rate limit bersama dan konfigurasi proxy yang benar. Logging operasional, migrasi foto lama yang tidak dikenal, backup, deployment, dan pengujian perangkat masih perlu diselesaikan sebelum produksi.
