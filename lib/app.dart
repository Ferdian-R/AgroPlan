import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:agroplan/routing/app_routes.dart';

import 'package:agroplan/data/repositories/api_lahan_repository.dart';
import 'package:agroplan/data/repositories/api_siklus_repository.dart';
import 'package:agroplan/data/repositories/api_laporan_repository.dart';
import 'package:agroplan/data/repositories/api_panen_repository.dart';
import 'package:agroplan/data/repositories/auth_repository.dart';
import 'package:agroplan/data/repositories/perawatan_repository.dart';
import 'package:agroplan/data/services/api_service.dart';
import 'package:agroplan/ui/auth/view_models/auth_provider.dart';
import 'package:agroplan/ui/lahan/view_models/lahan_provider.dart';
import 'package:agroplan/ui/laporan/view_models/laporan_provider.dart';
import 'package:agroplan/ui/perawatan/view_models/panen_provider.dart';
import 'package:agroplan/ui/perawatan/view_models/perawatan_provider.dart';
import 'package:agroplan/ui/lahan/view_models/siklus_provider.dart';
import 'package:agroplan/data/services/fcm_service.dart';
import 'package:agroplan/ui/core/theme/app_theme.dart';

/// Root Widget aplikasi AgroPlan.
/// Mengonfigurasi Provider, Tema, dan Rute Navigasi.
class AgroPlanApp extends StatefulWidget {
  final String initialRoute;

  const AgroPlanApp({super.key, this.initialRoute = '/splash'});

  @override
  State<AgroPlanApp> createState() => _AgroPlanAppState();
}

class _AgroPlanAppState extends State<AgroPlanApp> {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  final ApiService _apiService = const ApiService();

  @override
  void initState() {
    super.initState();
    FcmService.navigatorKey = _navigatorKey;
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        // Provider autentikasi
        ChangeNotifierProvider(
          create: (_) =>
              AuthProvider(repository: AuthRepository(service: _apiService)),
        ),
        // Provider manajemen lahan (Modul 1) - REST API MySQL
        ChangeNotifierProvider(
          create: (_) => LahanProvider(
            repository: ApiLahanRepository(service: _apiService),
            autoLoad: false,
          ),
        ),
        // Provider siklus tanam (Modul 1: FR-05) - REST API MySQL
        ChangeNotifierProvider(
          create: (_) => SiklusProvider(
            repository: ApiSiklusRepository(service: _apiService),
            autoLoad: false,
          ),
        ),
        // Provider monitoring kondisi lahan (Modul 2) - REST API MySQL
        ChangeNotifierProvider(
          create: (_) => LaporanProvider(
            repository: ApiLaporanRepository(service: _apiService),
            autoLoad: false,
          ),
        ),
        // Provider jadwal perawatan & estimasi panen (Modul 3)
        ChangeNotifierProvider(
          create: (_) => PerawatanProvider(
            repository: PerawatanRepository(service: _apiService),
            ownsRepository: true,
          ),
        ),
        // Provider pencatatan & riwayat panen (Modul 3: FR-17 & FR-18) - REST API MySQL
        ChangeNotifierProvider(
          create: (_) => PanenProvider(
            repository: ApiPanenRepository(service: _apiService),
            autoLoad: false,
          ),
        ),
      ],
      child: MaterialApp(
        title: 'AgroPlan',
        navigatorKey: _navigatorKey,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        // Alur pengguna dimulai dari layar Splash Screen pada root '/'
        initialRoute: widget.initialRoute,
        routes: AppRoutes.routes,
        onUnknownRoute: AppRoutes.unknown,
      ),
    );
  }
}
