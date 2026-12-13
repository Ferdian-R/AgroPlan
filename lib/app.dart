import 'dart:async';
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
import 'package:agroplan/data/services/api_service.dart';
import 'package:agroplan/data/services/lahan_cache.dart';
import 'package:agroplan/data/services/api_cache_service.dart';
import 'package:agroplan/data/services/offline_manager.dart';
import 'package:agroplan/data/services/photo_cache_service.dart';
import 'package:agroplan/ui/core/widgets/offline_info_dialog.dart';
import 'package:agroplan/ui/auth/view_models/auth_provider.dart';
import 'package:agroplan/ui/lahan/view_models/lahan_provider.dart';
import 'package:agroplan/ui/laporan/view_models/laporan_provider.dart';
import 'package:agroplan/ui/perawatan/view_models/panen_provider.dart';
import 'package:agroplan/ui/perawatan/view_models/perawatan_provider.dart';
import 'package:agroplan/ui/lahan/view_models/siklus_provider.dart';
import 'package:agroplan/data/services/fcm_service.dart';
import 'package:agroplan/ui/core/theme/app_theme.dart';

/// Root Widget aplikasi AgroPlan.
/// Mengonfigurasi Provider, Tema, Rute Navigasi, serta Handler Sesi 401 Global.
class AgroPlanApp extends StatefulWidget {
  final String initialRoute;

  const AgroPlanApp({super.key, this.initialRoute = '/'});

  @override
  State<AgroPlanApp> createState() => _AgroPlanAppState();
}

class _AgroPlanAppState extends State<AgroPlanApp> {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  final CachedApiService _apiService = CachedApiService();
  late final OfflineManager _offlineManager = OfflineManager();
  bool _handlingUnauthorized = false;

  static bool get _supportsMobileOffline =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  @override
  void initState() {
    super.initState();
    FcmService.navigatorKey = _navigatorKey;
    _apiService.staleResources.addListener(_onStaleResourcesChanged);
    ApiService.onUnauthorized = _onGlobalUnauthorized;
  }

  @override
  void dispose() {
    if (ApiService.onUnauthorized == _onGlobalUnauthorized) {
      ApiService.onUnauthorized = null;
    }
    _apiService.staleResources.removeListener(_onStaleResourcesChanged);
    _offlineManager.dispose();
    super.dispose();
  }

  void _onStaleResourcesChanged() {
    if (_apiService.staleResources.value.isEmpty) {
      OfflineInfoDialog.resetOfflineNotice();
      return;
    }
    OfflineInfoDialog.notifyCachedModeOnce(
      _navigatorKey.currentContext,
      pendingCount: _offlineManager.pendingCount,
    );
  }

  void _onGlobalUnauthorized() {
    if (_handlingUnauthorized) return;
    final ctx = _navigatorKey.currentContext;
    if (ctx == null || !ctx.mounted) return;
    AuthProvider? auth;
    try {
      auth = ctx.read<AuthProvider>();
    } catch (_) {
      return;
    }
    if (!auth.isAuthenticated) return;

    _handlingUnauthorized = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        final activeCtx = _navigatorKey.currentContext;
        if (activeCtx == null || !activeCtx.mounted) return;
        final authProvider = activeCtx.read<AuthProvider>();
        if (!authProvider.isAuthenticated) return;

        await _offlineManager.activate(null);
        _apiService.setAccount(null);
        PhotoCacheService.instance.setAccount(null);
        OfflineInfoDialog.resetOfflineNotice();

        if (!activeCtx.mounted) return;
        activeCtx.read<LahanProvider>().clearData();
        activeCtx.read<SiklusProvider>().clearData();
        activeCtx.read<LaporanProvider>().clearData();
        activeCtx.read<PerawatanProvider>().clearData();
        activeCtx.read<PanenProvider>().clearData();
        authProvider.logout();

        _navigatorKey.currentState?.pushNamedAndRemoveUntil('/login', (_) => false);
        final loginCtx = _navigatorKey.currentContext;
        if (loginCtx != null && loginCtx.mounted) {
          unawaited(
            showDialog<void>(
              context: loginCtx,
              builder: (_) => const OfflineInfoDialog(
                title: 'Sesi Masuk Berakhir',
                message:
                    'Sesi Anda telah kedaluwarsa. Silakan masuk kembali untuk melanjutkan. Data yang tersimpan di perangkat tetap aman.',
                icon: Icons.lock_clock_outlined,
                buttonText: 'Masuk Kembali',
              ),
            ),
          );
        }
      } finally {
        _handlingUnauthorized = false;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<CachedApiService>.value(value: _apiService),
        ChangeNotifierProvider<OfflineManager>.value(value: _offlineManager),
        ChangeNotifierProvider(
          create: (_) =>
              AuthProvider(repository: AuthRepository(service: _apiService)),
        ),
        ChangeNotifierProvider(
          create: (context) => LahanProvider(
            repository: ApiLahanRepository(service: _apiService),
            cache: SqliteLahanCache(),
            offline: _supportsMobileOffline ? context.read<OfflineManager>() : null,
            autoLoad: false,
          ),
        ),
        ChangeNotifierProvider(
          create: (context) => SiklusProvider(
            repository: ApiSiklusRepository(service: _apiService),
            offline: _supportsMobileOffline ? context.read<OfflineManager>() : null,
            autoLoad: false,
          ),
        ),
        ChangeNotifierProvider(
          create: (context) => LaporanProvider(
            repository: ApiLaporanRepository(service: _apiService),
            offline: _supportsMobileOffline ? context.read<OfflineManager>() : null,
            autoLoad: false,
          ),
        ),
        ChangeNotifierProvider(
          create: (context) => PerawatanProvider(
            repository: PerawatanRepository(service: _apiService),
            ownsRepository: true,
            offline: _supportsMobileOffline ? context.read<OfflineManager>() : null,
            cacheService: _apiService,
          ),
        ),
        ChangeNotifierProvider(
          create: (context) => PanenProvider(
            repository: ApiPanenRepository(service: _apiService),
            offline: _supportsMobileOffline ? context.read<OfflineManager>() : null,
            autoLoad: false,
          ),
        ),
      ],
      child: MaterialApp(
        title: 'AgroPlan',
        navigatorKey: _navigatorKey,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        initialRoute: widget.initialRoute,
        // Navigator default membentuk '/' dan '/login' sekaligus. Karena '/'
        // adalah splash, timer tersembunyi dapat mengubah layar setelah masuk.
        onGenerateInitialRoutes: (name) {
          final builder = AppRoutes.routes[name];
          if (builder == null) return [AppRoutes.unknown(RouteSettings(name: name))];
          return [MaterialPageRoute<void>(settings: RouteSettings(name: name), builder: builder)];
        },
        routes: AppRoutes.routes,
        onUnknownRoute: AppRoutes.unknown,
      ),
    );
  }
}
