# AgroPlan

AgroPlan membantu pengguna mengelola lahan, siklus tanam, laporan kondisi,
jadwal perawatan, dan hasil panen. Aplikasi terdiri dari Flutter sebagai
antarmuka, REST API Node.js/Express, MySQL, dan Firebase Cloud Messaging (FCM).

## Mulai membaca kode

- `lib/main.dart` dan `lib/app.dart`: inisialisasi dan susunan aplikasi.
- `lib/ui/`: layar dan view model berdasarkan fitur.
- `lib/domain/models/`: bentuk data yang digunakan aplikasi.
- `lib/data/`: repository dan service untuk API, sesi, dan notifikasi.
- `backend/src/routes/`, `controllers/`, `services/`, dan `repositories/`:
  urutan pemrosesan request sampai akses database.
- `backend/database/`: skema, migrasi, dan data referensi.
- `test/` dan `backend/tests/`: pengujian Flutter dan backend.

Lihat [ARSITEKTUR.md](ARSITEKTUR.md) untuk alur aplikasi dan
[backend/README.md](backend/README.md) untuk konfigurasi API dan database.

Daftar lahan, siklus tanam, jadwal perawatan, laporan, dan riwayat panen
menyimpan cache SQLite lokal di Android/iOS berdasarkan akun dan alamat server.
Setelah sesi berhasil divalidasi, data lahan tersimpan dapat tampil sementara.
Untuk empat daftar lainnya, data tersimpan digunakan saat permintaan jaringan
gagal; indikator ditampilkan jika data mungkin belum terbaru.
Login awal memerlukan koneksi. Setelah akun diverifikasi server dan sesi
tersimpan aman, aplikasi dapat membuka sesi lokal yang belum kedaluwarsa saat
koneksi terputus. Server tidak dapat memeriksa pencabutan akses ketika offline;
perangkat dan data cache harus dilindungi pengguna. Akun yang ditolak server
tidak dibuka sebagai sesi offline. Laporan kondisi baru beserta foto dan
perubahan status jadwal dapat dimasukkan ke antrean lokal. Operasi lain seperti
membuat lahan atau siklus dan mengedit laporan tetap memerlukan server. Foto
server yang sudah ada tidak otomatis tersedia offline. Cache bukan penyimpanan
terenkripsi dan bukan pengganti backup server.

`offline_outbox.dart` menyimpan operasi di SQLite terpisah dan menyalin foto
ke direktori aplikasi. `offline_manager.dart` mengirim antrean berurutan saat
aplikasi aktif, saat perubahan disimpan, dan setiap 30 detik; ID operasi yang
sama dipakai untuk retry. Penguncian sinkronisasi saat ini berlaku di satu
isolate. Menu **Perubahan di HP** menampilkan kesalahan dan pilihan mencoba
kembali atau menghentikan pengiriman tanpa menghapus data lokal. Konflik tidak
otomatis menimpa data server. Salinan foto dan antrean tidak dienkripsi oleh
kode ini. Tidak ada jaminan sinkronisasi saat aplikasi berhenti atau HP mati.

Sinkronisasi memerlukan migrasi backend `004_offline_operations.sql`; migrasi
belum diterapkan pada database pengguna. Uji cadangan dan migrasi di salinan
terlebih dahulu. Saat antrean belum terkirim, pengingat FCM backend masih
mengikuti data server. Pengujian alur penuh pada HP tetap diperlukan sebelum
penggunaan di lapangan.

## Menjalankan dan menguji

Siapkan Flutter, Node.js, MySQL dan konfigurasi Firebase terlebih dahulu.
Ikuti petunjuk backend untuk menyiapkan `.env` dan database; jangan menjalankan
skema baru pada database yang sudah berisi data tanpa backup dan audit.

```powershell
# Dari folder backend
npm.cmd install
npm.cmd start

# Dari folder utama proyek, di terminal lain
flutter pub get
flutter run --dart-define=API_BASE_URL=http://IP_KOMPUTER:3000/api
```

Ganti `IP_KOMPUTER` dengan alamat yang dapat diakses HP. Untuk server online,
gunakan URL HTTPS server. Jangan memasukkan kunci service account, `.env`, atau
data pribadi ke Git.

```powershell
flutter analyze --no-pub
flutter test --no-pub
cd backend
npm.cmd test
```

Tes MySQL terisolasi memiliki persyaratan tersendiri; baca petunjuk di
`backend/README.md` sebelum menjalankannya. Pengujian otomatis tetap perlu
dilengkapi pengujian di perangkat dan persiapan konfigurasi rilis.
