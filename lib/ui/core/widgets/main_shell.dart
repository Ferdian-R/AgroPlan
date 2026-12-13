import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:agroplan/data/services/fcm_service.dart';
import 'package:agroplan/config/api_config.dart';
import 'package:agroplan/data/services/api_cache_service.dart';
import 'package:agroplan/data/services/offline_manager.dart';
import 'package:agroplan/ui/auth/view_models/auth_provider.dart';
import 'package:agroplan/ui/core/theme/app_colors.dart';
import 'package:agroplan/ui/core/widgets/floating_nav_bar.dart';
import 'package:agroplan/ui/home/widgets/home_screen.dart';
import 'package:agroplan/ui/lahan/view_models/lahan_provider.dart';
import 'package:agroplan/ui/lahan/view_models/siklus_provider.dart';
import 'package:agroplan/ui/lahan/widgets/daftar_lahan_screen.dart';
import 'package:agroplan/ui/lahan/widgets/daftar_siklus_screen.dart';
import 'package:agroplan/ui/laporan/view_models/laporan_provider.dart';
import 'package:agroplan/ui/notifikasi/widgets/pusat_notifikasi_screen.dart';
import 'package:agroplan/ui/perawatan/view_models/panen_provider.dart';
import 'package:agroplan/ui/perawatan/view_models/perawatan_provider.dart';
import 'package:agroplan/ui/profil/widgets/profil_screen.dart';

/// Shell navigasi utama aplikasi AgroPlan yang membungkus 5 tab utama.
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    // Muat data pengguna aktif dari API setelah sesi autentikasi tersedia,
    // lalu tangani navigasi notifikasi FCM tertunda (kondisi terminated).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final auth = context.read<AuthProvider>();
      if (auth.isAuthenticated) {
        unawaited(context.read<OfflineManager?>()?.activate(
          auth.userId == null ? null : '${ApiConfig.baseUrl}|${auth.userId}',
        ));
        context.read<CachedApiService?>()?.setAccount(
          auth.userId == null ? null : '${ApiConfig.baseUrl}|${auth.userId}',
        );
        context.read<LahanProvider>().setCacheAccount(
          auth.userId == null ? null : '${ApiConfig.baseUrl}|${auth.userId}',
        );
        unawaited(context.read<LahanProvider>().loadDaftarLahan());
        unawaited(context.read<SiklusProvider>().loadDaftarSiklus());
        unawaited(context.read<LaporanProvider>().loadDaftarLaporan());
        unawaited(context.read<PerawatanProvider>().loadJadwalDariApi());
        unawaited(context.read<PanenProvider>().loadRiwayatPanen());
      }
      FcmService.consumePendingNavigation();
    });
  }

  // Daftar layar untuk masing-masing tab
  final List<Widget> _screens = const [
    HomeScreen(),
    DaftarLahanScreen(),
    DaftarSiklusScreen(),
    PusatNotifikasiScreen(),
    ProfilScreen(),
  ];

  // Definisi item navigasi
  static const List<FloatingNavItem> _navItems = [
    FloatingNavItem(
      icon: Icons.home_outlined,
      activeIcon: Icons.home,
      label: 'Beranda',
    ),
    FloatingNavItem(
      icon: Icons.yard_outlined,
      activeIcon: Icons.yard,
      label: 'Lahan',
    ),
    FloatingNavItem(
      icon: Icons.calendar_today_outlined,
      activeIcon: Icons.calendar_today,
      label: 'Tanam',
    ),
    FloatingNavItem(
      icon: Icons.notifications_none_outlined,
      activeIcon: Icons.notifications,
      label: 'Notifikasi',
    ),
    FloatingNavItem(
      icon: Icons.person_outline,
      activeIcon: Icons.person,
      label: 'Profil',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.homeBackground,
      body: Column(children: [
        if (context.watch<AuthProvider>().isOfflineSession)
          const SafeArea(bottom: false, child: Material(
            color: Color(0xfffff4d7),
            child: Padding(padding: EdgeInsets.all(12),
              child: Text('Mode offline: membuka data tersimpan. Akses akun belum dapat diperiksa kembali oleh server.', textAlign: TextAlign.center)),
          )),
        Expanded(child: IndexedStack(
        index: _currentIndex,
        children: _screens,
      )),
      ]),
      // Sembunyikan bottom nav bawaan; gunakan floating nav via bottomNavigationBar
      bottomNavigationBar: FloatingNavBar(
        currentIndex: _currentIndex,
        items: _navItems,
        onTap: (index) {
          setState(() {
            _currentIndex = index;
          });
        },
      ),
    );
  }
}
