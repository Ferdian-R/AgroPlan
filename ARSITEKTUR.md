# Arsitektur AgroPlan (Flutter MVVM & Backend Service-Repository)

## 1. Struktur Frontend (`lib/`)
Aplikasi Flutter mengikuti arsitektur berlapis MVVM ala panduan resmi Flutter:

- `lib/ui/core/` — Tema (`theme/`), widget bersama (`floating_nav_bar.dart`, `in_app_notification_banner.dart`, dll.), dan `main_shell.dart`.
- `lib/ui/<fitur>/view_models/` — ViewModel berbasis `ChangeNotifier` (`AuthProvider`, `LahanProvider`, `SiklusProvider`, `LaporanProvider`, `PerawatanProvider`, `PanenProvider`).
- `lib/ui/<fitur>/widgets/` — Layar deklaratif untuk setiap fitur (`splash`, `auth`, `home`, `lahan`, `laporan`, `perawatan`, `notifikasi`, `profil`).
- `lib/domain/models/` — Entitas domain bersih (`Lahan`, `SiklusTanam`, `LaporanKondisi`, `JadwalPerawatan`, `RiwayatPanen`, `ReferensiKomoditas`, `PushNotificationMessage`).
- `lib/data/repositories/` — Single Source of Truth akses data REST API (`AuthRepository`, `ApiLahanRepository`, `ApiSiklusRepository`, `ApiLaporanRepository`, `PerawatanRepository`, `ApiPanenRepository`).
- `lib/data/services/` — Pembungkus transport & platform stateless:
  - `api_service.dart` — HTTP client dengan manajemen token JWT Bearer terisolasi per origin.
  - `fcm_service.dart` — Firebase Cloud Messaging (FCM) berbasis Firebase Installation ID (FID) menggunakan `onRegistered` + `register()`, penanganan Foreground/Background/Terminated, sinkronisasi FID dengan JWT, dan navigasi aman tervalidasi kepemilikan akun.
- `lib/config/` — `api_config.dart` (konfigurasi base URL & daftar endpoint).
- `lib/routing/` — `app_routes.dart` (pemetaan named routes).
- `lib/utils/` — `validators.dart` (validasi input bersama).
- `lib/firebase_options.dart` — Konfigurasi FlutterFire untuk project Firebase `agroplan-ffbea`.

## 2. Alur Autentikasi & Siklus Data
1. Saat aplikasi dimulai, provider API tidak melakukan request sebelum sesi autentikasi tersedia (`autoLoad: false`).
2. Setelah login/registrasi berhasil, token JWT disimpan di `ApiService`, FID perangkat disinkronkan ke `POST /api/notifikasi/register-device`, dan `MainShell` memuat seluruh data milik pengguna aktif.
3. Saat logout melalui `ProfilScreen`, seluruh state 5 provider dibersihkan (`clearData()`), FID dinonaktifkan pada server (`POST /api/notifikasi/unregister-device`), token JWT dihapus, dan pengguna diarahkan kembali ke `/login`.

## 3. Struktur Backend (`backend/`)
- `backend/src/routes/api.js` — Router terpusat dengan rate limit untuk `/auth/*` dan middleware JWT (`authenticate`) untuk seluruh endpoint terproteksi (`/lahan`, `/siklus`, `/laporan`, `/jadwal`, `/panen`, `/notifikasi`).
- `backend/src/controllers/` — `apiController.js` & `notifikasiController.js`.
- `backend/src/services/` — Logika bisnis, validasi input, `fcmService.js` (Firebase Admin SDK `FidMessage`), dan `notificationScheduler.js` (`node-cron` zona waktu `Asia/Jakarta`).
- `backend/src/repositories/` — Query SQL terparameterisasi dan helper transaksi (`store.js`).
- `backend/database/` — Skema awal (`migrations/001_initial.sql`), tabel FCM (`migrations/002_fcm_notifications.sql`), dan seed referensi 6 komoditas & 36 kegiatan sesuai PRD Tabel 2.5.3 (`seeds/001_referensi.sql`).

## 4. Kesesuaian PRD v2.0 & Pembaruan Keputusan Tim
- **FR-01 s.d. FR-19** terimplementasi penuh, termasuk filter riwayat laporan & jadwal per siklus (FR-09 & FR-14), estimasi panen berbasis siklus aktif (FR-16), penyesuaian jadwal perubahan tanggal tanam yang mempertahankan status `Ditunda` & `Selesai` (FR-13 / PRD 2.5.3), serta opsi coba lagi / simpan tanpa foto saat upload gagal (Flow 7a).
- **Pembaruan Kebijakan Tim (untuk dicatat pada PRD v2.1):**
  1. Sistem notifikasi dimigrasikan dari local notification ke **Firebase Cloud Messaging (FCM)** berbasis FID dengan backend scheduler (`Asia/Jakarta`).
  2. **FR-05** mendukung banyak siklus tanam aktif pada satu lahan (multi-komoditas / tumpang sari).
  3. Seluruh elemen Out-of-Scope (cuaca, edukasi panduan tanam, placeholder) telah dibersihkan dari antarmuka utama.
