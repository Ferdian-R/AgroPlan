import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:agroplan/domain/models/lahan.dart';
import 'package:agroplan/ui/lahan/view_models/lahan_provider.dart';
import 'package:agroplan/ui/core/theme/app_colors.dart';
import 'package:agroplan/ui/core/theme/app_spacing.dart';
import 'package:agroplan/ui/core/theme/app_text_styles.dart';
import 'package:agroplan/ui/core/widgets/lahan_actions_sheet.dart';
import 'package:agroplan/ui/core/widgets/land_card.dart';
import 'package:agroplan/ui/lahan/widgets/detail_lahan_screen.dart';
import 'package:agroplan/ui/lahan/widgets/tambah_lahan_screen.dart';
import 'package:agroplan/data/services/offline_manager.dart';
import 'package:agroplan/ui/core/widgets/offline_info_dialog.dart';

/// Layar Daftar Seluruh Lahan (Modul 1: Manajemen Lahan).
///
/// Menampilkan seluruh lahan milik pengguna dalam bentuk Grid 2 kolom,
/// dilengkapi dengan tombol Edit, Hapus, dan FAB Tambah Lahan.
class DaftarLahanScreen extends StatelessWidget {
  const DaftarLahanScreen({super.key});

  Future<void> _bukaDetailLahan(BuildContext context, Lahan lahan) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => DetailLahanScreen(lahan: lahan),
      ),
    );
  }

  Future<void> _bukaFormLahan(BuildContext context, [Lahan? lahan]) async {
    await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => TambahLahanScreen(lahanToEdit: lahan),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.homeBackground,
      appBar: AppBar(
        title: Text(
          'Daftar Lahan',
          style: AppTextStyles.sectionTitle.copyWith(fontSize: 18),
        ),
        backgroundColor: Colors.white,
        foregroundColor: AppColors.textPrimary,
        elevation: 0.5,
      ),
      body: Consumer<LahanProvider>(
        builder: (context, provider, _) {
          if (!provider.isLoading && provider.usingCache && provider.errorMessage != null) {
            int pendingCount = 0;
            try {
              pendingCount = context.read<OfflineManager?>()?.pendingCount ?? 0;
            } catch (_) {}
            OfflineInfoDialog.notifyCachedModeOnce(context, pendingCount: pendingCount);
          }
          final list = provider.lahanList;

          if (list.isEmpty && provider.isLoading) {
            return const Center(child: CircularProgressIndicator());
          }
          if (list.isEmpty && provider.errorMessage != null) {
            return Center(child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.cloud_off_outlined, size: 42, color: AppColors.iconMuted),
                const SizedBox(height: 12),
                const Text('Data lahan belum dapat dimuat', textAlign: TextAlign.center),
                const SizedBox(height: 8),
                const Text('Periksa koneksi dan coba lagi. Data yang tersimpan tidak dihapus.', textAlign: TextAlign.center),
                const SizedBox(height: 12),
                FilledButton(onPressed: provider.loadDaftarLahan, child: const Text('Coba lagi')),
              ]),
            ));
          }

          if (list.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.p32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        color: AppColors.chipGreenBg,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Icon(
                        Icons.landscape_outlined,
                        size: 40,
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.p20),
                    Text(
                      'Belum Ada Lahan',
                      style: AppTextStyles.sectionTitle,
                    ),
                    const SizedBox(height: AppSpacing.p8),
                    Text(
                      'Tekan tombol "+ Tambah Lahan" untuk\nmendaftarkan lahan pertanian Anda.',
                      textAlign: TextAlign.center,
                      style: AppTextStyles.cardSubtitle.copyWith(fontSize: 14),
                    ),
                  ],
                ),
              ),
            );
          }

          return GridView.builder(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screenPadding,
              AppSpacing.p16,
              AppSpacing.screenPadding,
              100, // Ruang untuk FAB
            ),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: AppSpacing.p12,
              mainAxisSpacing: AppSpacing.p12,
              childAspectRatio: 0.72,
            ),
            itemCount: list.length,
            itemBuilder: (context, index) {
              final lahan = list[index];
              return LandCard(
                lahan: lahan,
                onTap: () => _bukaDetailLahan(context, lahan),
                onMenuPressed: () => showLahanActionsSheet(context, lahan),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab_lahan',
        onPressed: () => _bukaFormLahan(context),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Tambah Lahan'),
      ),
    );
  }
}
