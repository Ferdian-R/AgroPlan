import 'package:flutter/material.dart';
import 'package:agroplan/data/services/fcm_service.dart';
import 'package:agroplan/ui/core/theme/app_colors.dart';
import 'package:agroplan/ui/core/widgets/floating_nav_bar.dart';
import 'package:agroplan/ui/home/widgets/home_screen.dart';
import 'package:agroplan/ui/lahan/widgets/daftar_lahan_screen.dart';
import 'package:agroplan/ui/lahan/widgets/daftar_siklus_screen.dart';
import 'package:agroplan/ui/notifikasi/widgets/pusat_notifikasi_screen.dart';
import 'package:agroplan/ui/core/widgets/placeholder_screen.dart';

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
    // Tangani navigasi notifikasi FCM dari kondisi terminated (getInitialMessage)
    // setelah MainShell siap dan pengguna sudah masuk ke aplikasi.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      FcmService.consumePendingNavigation();
    });
  }

  // Daftar layar untuk masing-masing tab
  final List<Widget> _screens = const [
    HomeScreen(),
    DaftarLahanScreen(),
    DaftarSiklusScreen(),
    PusatNotifikasiScreen(),
    PlaceholderScreen(
      title: 'Profil Petani',
      subtitle: 'Informasi akun pengguna dan pengaturan aplikasi AgroPlan.',
      icon: Icons.person_outline,
    ),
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
      body: IndexedStack(
        index: _currentIndex,
        children: _screens,
      ),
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
