import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:provider/provider.dart';
import 'package:agroplan/routing/app_routes.dart';

import 'package:agroplan/data/repositories/api_lahan_repository.dart';
import 'package:agroplan/data/repositories/api_siklus_repository.dart';
import 'package:agroplan/data/repositories/api_laporan_repository.dart';
import 'package:agroplan/data/repositories/api_panen_repository.dart';
import 'package:agroplan/data/repositories/auth_repository.dart';
import 'package:agroplan/data/repositories/perawatan_repository.dart';
import 'package:agroplan/data/services/lahan_cache.dart';
import 'package:agroplan/data/services/api_cache_service.dart';
import 'package:agroplan/data/services/offline_manager.dart';
import 'package:agroplan/ui/core/widgets/offline_queue_dialog.dart';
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
  final CachedApiService _apiService = CachedApiService();

  @override
  void initState() {
    super.initState();
    FcmService.navigatorKey = _navigatorKey;
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<CachedApiService>.value(value: _apiService),
        ChangeNotifierProvider(create: (_) => OfflineManager()),
        // Provider autentikasi
        ChangeNotifierProvider(
          create: (_) =>
              AuthProvider(repository: AuthRepository(service: _apiService)),
        ),
        // Provider manajemen lahan (Modul 1) - REST API MySQL
        ChangeNotifierProvider(
          create: (_) => LahanProvider(
            repository: ApiLahanRepository(service: _apiService),
            cache: SqliteLahanCache(),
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
          create: (context) => LaporanProvider(
            repository: ApiLaporanRepository(service: _apiService),
            offline: !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS)
                ? context.read<OfflineManager>() : null,
            autoLoad: false,
          ),
        ),
        // Provider jadwal perawatan & estimasi panen (Modul 3)
        ChangeNotifierProvider(
          create: (context) => PerawatanProvider(
            repository: PerawatanRepository(service: _apiService),
            ownsRepository: true,
            offline: !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS)
                ? context.read<OfflineManager>() : null,
            cacheService: _apiService,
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
        builder: (context, child) => ValueListenableBuilder<Set<String>>(
          valueListenable: _apiService.staleResources,
          builder: (context, stale, _) => Column(children: [
            Consumer<OfflineManager>(
              builder: (context, offline, _) => offline.pendingCount == 0
                  ? const SizedBox.shrink()
                  : SafeArea(
                      bottom: false,
                      child: Material(
                        color: const Color(0xfffff4d7),
                        child: ListTile(
                          dense: true,
                          title: Text('${offline.pendingCount} perubahan belum terkirim'),
                          subtitle: const Text('Pengingat server mengikuti data yang sudah dikirim.'),
                          trailing: TextButton(
                            onPressed: () => showDialog<void>(context: context,
                                builder: (_) => const OfflineQueueDialog()),
                            child: const Text('Lihat'),
                          ),
                        ),
                      ),
                    ),
            ),
            if (stale.isNotEmpty)
              SafeArea(bottom: false, child: Material(
                color: const Color(0xfffff4d7),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Text('Menampilkan data tersimpan (${stale.join(', ')}); data mungkin belum terbaru.',
                      textAlign: TextAlign.center),
                ),
              )),
            Expanded(child: child ?? const SizedBox.shrink()),
          ]),
        ),
        // Alur pengguna dimulai dari layar Splash Screen pada root '/'
        initialRoute: widget.initialRoute,
        routes: AppRoutes.routes,
        onUnknownRoute: AppRoutes.unknown,
      ),
    );
  }
}
