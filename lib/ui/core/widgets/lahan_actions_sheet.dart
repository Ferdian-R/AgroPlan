import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:agroplan/domain/models/lahan.dart';
import 'package:agroplan/ui/core/theme/app_colors.dart';
import 'package:agroplan/ui/core/theme/app_spacing.dart';
import 'package:agroplan/ui/core/theme/app_text_styles.dart';
import 'package:agroplan/ui/lahan/view_models/lahan_provider.dart';
import 'package:agroplan/ui/lahan/view_models/siklus_provider.dart';
import 'package:agroplan/ui/lahan/widgets/tambah_lahan_screen.dart';

/// Bottom sheet aksi cepat lahan (Edit & Hapus) yang dipakai ulang di Beranda dan Daftar Lahan.
Future<void> showLahanActionsSheet(BuildContext context, Lahan lahan) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.screenPadding,
          vertical: AppSpacing.p16,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.divider,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: AppSpacing.p12),
            Text(
              lahan.namaLahan,
              style: AppTextStyles.sectionTitle.copyWith(fontSize: 16),
            ),
            const SizedBox(height: AppSpacing.p8),
            ListTile(
              leading: const Icon(Icons.edit_outlined, color: AppColors.primary),
              title: const Text('Edit Informasi Lahan'),
              onTap: () {
                Navigator.pop(ctx);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => TambahLahanScreen(lahanToEdit: lahan),
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline, color: AppColors.error),
              title: const Text('Hapus Lahan', style: TextStyle(color: AppColors.error)),
              onTap: () {
                Navigator.pop(ctx);
                _konfirmasiHapusLahan(context, lahan);
              },
            ),
          ],
        ),
      ),
    ),
  );
}

Future<void> _konfirmasiHapusLahan(BuildContext context, Lahan lahan) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppSpacing.radiusCard)),
      backgroundColor: Colors.white,
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.error.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.delete_outline, color: AppColors.error, size: 22),
          ),
          const SizedBox(width: 10),
          const Text('Hapus Lahan?'),
        ],
      ),
      content: Text(
        'Apakah Anda yakin ingin menghapus "${lahan.namaLahan}"? Data rencana tanam dan jadwal terkait juga akan terpengaruh.',
        style: AppTextStyles.cardSubtitle.copyWith(fontSize: 14),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('Batal'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.error,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
          onPressed: () => Navigator.pop(dialogContext, true),
          child: const Text('Hapus'),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return;

  await context.read<SiklusProvider>().batalkanPengingatUntukLahan(lahan.idLahan);
  if (!context.mounted) return;
  final success = await context.read<LahanProvider>().hapusLahan(lahan.idLahan);
  if (!context.mounted) return;

  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(
        success
            ? 'Lahan "${lahan.namaLahan}" berhasil dihapus'
            : context.read<LahanProvider>().errorMessage ?? 'Lahan belum dapat dihapus. Coba lagi.',
      ),
      backgroundColor: success ? AppColors.textPrimary : AppColors.error,
      behavior: SnackBarBehavior.floating,
    ),
  );
}
