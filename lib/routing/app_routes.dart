import 'package:flutter/material.dart';
import 'package:agroplan/ui/auth/widgets/forgot_password_screen.dart';
import 'package:agroplan/ui/auth/widgets/login_screen.dart';
import 'package:agroplan/ui/auth/widgets/register_screen.dart';
import 'package:agroplan/ui/home/widgets/home_screen.dart';
import 'package:agroplan/ui/core/widgets/main_shell.dart';
import 'package:agroplan/ui/perawatan/widgets/estimasi_panen_screen.dart';
import 'package:agroplan/ui/perawatan/widgets/jadwal_list_screen.dart';
import 'package:agroplan/ui/perawatan/widgets/riwayat_panen_screen.dart';
import 'package:agroplan/ui/perawatan/widgets/tambah_panen_screen.dart';
import 'package:agroplan/ui/lahan/widgets/tambah_lahan_screen.dart';
import 'package:agroplan/ui/lahan/widgets/daftar_lahan_screen.dart';
import 'package:agroplan/ui/lahan/widgets/daftar_siklus_screen.dart';
import 'package:agroplan/ui/laporan/widgets/riwayat_laporan_screen.dart';
import 'package:agroplan/ui/laporan/widgets/tambah_laporan_screen.dart';
import 'package:agroplan/ui/notifikasi/widgets/pusat_notifikasi_screen.dart';
import 'package:agroplan/ui/profil/widgets/profil_screen.dart';
import 'package:agroplan/ui/splash/widgets/splash_screen.dart';

class AppRoutes {
  const AppRoutes._();
  static final Map<String, WidgetBuilder> routes = {
    '/': (context) => const SplashScreen(),
    '/splash': (context) => const SplashScreen(),
    '/login': (context) => const LoginScreen(),
    '/register': (context) => const RegisterScreen(),
    '/forgot-password': (context) => const ForgotPasswordScreen(),
    '/main': (context) => const MainShell(),
    '/home': (context) => const HomeScreen(),
    '/jadwal-perawatan': (context) => const JadwalListScreen(),
    '/estimasi-panen': (context) => const EstimasiPanenScreen(),
    '/riwayat-panen': (context) => const RiwayatPanenScreen(),
    '/tambah-panen': (context) => const TambahPanenScreen(),
    '/tambah-lahan': (context) => const TambahLahanScreen(),
    '/daftar-lahan': (context) => const DaftarLahanScreen(),
    '/daftar-siklus': (context) => const DaftarSiklusScreen(),
    '/notifikasi': (context) => const PusatNotifikasiScreen(),
    '/laporan-kondisi': (context) => const RiwayatLaporanScreen(),
    '/tambah-laporan': (context) => const TambahLaporanScreen(),
    '/profil': (context) => const ProfilScreen(),
  };

  static Route<dynamic> unknown(RouteSettings settings) =>
      MaterialPageRoute(builder: (_) => const LoginScreen());
}
