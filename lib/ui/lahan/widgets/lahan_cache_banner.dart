import 'package:agroplan/data/services/api_cache_service.dart';
import 'package:agroplan/data/services/offline_manager.dart';
import 'package:agroplan/ui/core/widgets/offline_info_dialog.dart';
import 'package:agroplan/ui/lahan/view_models/lahan_provider.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Pengamat status cache lahan: tidak menampilkan banner di atas layar,
/// melainkan memicu pop-up informasi offline satu kali saat gagal memuat dari server.
class LahanCacheBanner extends StatelessWidget {
  const LahanCacheBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<LahanProvider>();
    if (!provider.isLoading && provider.usingCache && provider.errorMessage != null) {
      int pendingCount = 0;
      try {
        pendingCount = context.read<OfflineManager?>()?.pendingCount ?? 0;
      } catch (_) {}
      OfflineInfoDialog.notifyCachedModeOnce(context, pendingCount: pendingCount);
    } else if (!provider.isLoading && !provider.usingCache && provider.errorMessage == null) {
      bool hasStale = false;
      try {
        hasStale = context.read<CachedApiService?>()?.staleResources.value.isNotEmpty ?? false;
      } catch (_) {}
      if (!hasStale) {
        OfflineInfoDialog.resetOfflineNotice();
      }
    }
    return const SizedBox.shrink();
  }
}
