# Arsitektur frontend AgroPlan

Struktur sebelumnya mengelompokkan seluruh screen, provider, model, widget,
dan tema berdasarkan jenis file. Struktur sekarang mengelompokkan UI menurut
fitur di `lib/ui/<fitur>/widgets` dan `view_models`; `ui/core` berisi tema,
widget bersama, dan shell. Model aplikasi berada di `domain/models`, akses
data di `data/repositories`, layanan notifikasi platform di `data/services`,
konfigurasi API di `config`, routing di `routing/app_routes.dart`, dan
validasi bersama di `utils`. Komposisi Provider berada di `app.dart`.

Widget merupakan View. Kelas bernama `*Provider` tetap menggunakan
ChangeNotifier dan berperan sebagai ViewModel: menyajikan state dan operasi
kepada widget. Repository menjadi batas akses data; repository API yang ada
tetap menangani pemetaan JSON dan fallback mock. ApiService membungkus HTTP
dan disuntikkan ke repository; `app.dart` menghubungkan service, repository,
dan ViewModel. Repository perawatan memiliki daftar dan perubahan jadwal,
serta memberi tahu ViewModel yang mendengarkannya. ViewModel menyediakan
operasi dan state tampilan, termasuk persiapan jadwal yang sebelumnya berada
di layar. NotificationService membungkus plugin platform. Referensi komoditas
tetap dalam data layer dan disediakan kepada View melalui ViewModel;
model referensi berada di `domain/models`. Operasi lintas fitur memakai
callback bertipe, sehingga ViewModel tidak perlu mengimpor ViewModel lain.
Tidak ada dependency,
kelas Command/Result, atau use-case baru yang ditambahkan.

Kedua materi mengajarkan MVVM, repository, service, dan dependency injection.
Materi kedua memperlihatkan Command/Result sebagai pola untuk state operasi
asinkron; materi pertama juga menunjukkan method dan flag ChangeNotifier.
Untuk menjaga perilaku saat ini, proyek tetap memakai method dan flag yang
sudah ada. State tampilan seperti loading dan filter tetap di ViewModel atau
widget; daftar jadwal dan perubahan lokal berada di repository. Provider
lahan, siklus, laporan, dan panen mempertahankan snapshot UI dan repository
API mempertahankan fallback mock yang terpisah sebagaimana perilaku semula.
Karena fallback tersebut tidak persisten dan tidak disinkronkan, sistem belum
memiliki satu sumber data persisten yang konsisten antara server dan mock;
mengubahnya akan mengubah perilaku dan ditunda ke tahap integrasi.

Pekerjaan berikut sengaja ditunda karena mengubah perilaku: keamanan dan
pemisahan akun, fallback mock, hubungan lahan/siklus/laporan, konsistensi
perawatan dan panen, dan pengingat sesuai PRD. Backend dan database tidak
diubah dalam refactoring ini.
