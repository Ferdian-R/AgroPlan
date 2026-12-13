import 'package:agroplan/ui/core/theme/app_colors.dart';
import 'package:agroplan/ui/core/theme/app_text_styles.dart';
import 'package:agroplan/ui/core/widgets/offline_queue_dialog.dart';
import 'package:flutter/material.dart';

/// Pop-up terpadu untuk memberi tahu pengguna status mode offline
/// maupun konfirmasi data yang tersimpan sementara di perangkat.
class OfflineInfoDialog extends StatelessWidget {
  const OfflineInfoDialog({
    super.key,
    required this.title,
    required this.message,
    this.icon = Icons.cloud_off_rounded,
    this.iconColor = const Color(0xFFD97706),
    this.iconBgColor = const Color(0xFFFEF3C7),
    this.showQueueButton = false,
    this.buttonText = 'Mengerti',
  });

  final String title;
  final String message;
  final IconData icon;
  final Color iconColor;
  final Color iconBgColor;
  final bool showQueueButton;
  final String buttonText;

  static bool _isOfflineModalOpen = false;
  static bool _notifiedForOfflineSession = false;

  /// Reset penanda notifikasi offline saat koneksi/data segar kembali tersedia.
  static void resetOfflineNotice() {
    _notifiedForOfflineSession = false;
  }

  /// Menampilkan pop-up satu kali per sesi offline saat data tersimpan ditampilkan.
  static void notifyCachedModeOnce(
    BuildContext? context, {
    int pendingCount = 0,
  }) {
    if (_notifiedForOfflineSession || _isOfflineModalOpen || context == null) {
      return;
    }
    _notifiedForOfflineSession = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!context.mounted) return;
      showCachedMode(context, pendingCount: pendingCount);
    });
  }

  /// Menampilkan pop-up status offline secara langsung.
  static Future<void> showCachedMode(
    BuildContext context, {
    int pendingCount = 0,
  }) async {
    if (_isOfflineModalOpen || !context.mounted) return;
    _isOfflineModalOpen = true;
    final pendingNote = pendingCount > 0
        ? '\n\nSaat ini ada $pendingCount perubahan yang menunggu dikirim saat koneksi kembali.'
        : '';
    try {
      final navigator = Navigator.of(context);
      final openQueue = await showDialog<bool>(
        context: context,
        builder: (_) => OfflineInfoDialog(
          title: 'Anda Sedang Offline',
          message:
              'Koneksi ke server tidak tersedia. Aplikasi menampilkan data yang tersimpan di perangkat Anda (mungkin belum terbaru).$pendingNote',
          showQueueButton: pendingCount > 0,
          buttonText: 'Mengerti',
        ),
      );
      if (openQueue == true && navigator.mounted) {
        await showDialog<void>(
          context: navigator.context,
          builder: (_) => const OfflineQueueDialog(),
        );
      }
    } finally {
      _isOfflineModalOpen = false;
    }
  }

  /// Menampilkan pop-up konfirmasi ketika data berhasil diinputkan saat offline.
  /// Mengembalikan `true` jika pengguna memilih untuk membuka antrean perubahan.
  static Future<bool> showSavedOffline(
    BuildContext context, {
    String title = 'Data Berhasil Diinputkan',
    required String message,
    bool showQueueButton = true,
    bool autoOpenQueue = true,
  }) async {
    final navigator = Navigator.of(context);
    final openQueue = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => OfflineInfoDialog(
        title: title,
        message: message,
        icon: Icons.cloud_done_outlined,
        iconColor: AppColors.primary,
        iconBgColor: AppColors.chipGreenBg,
        showQueueButton: showQueueButton,
        buttonText: 'OK',
      ),
    );
    if (openQueue == true && autoOpenQueue && navigator.mounted) {
      await showDialog<void>(
        context: navigator.context,
        builder: (_) => const OfflineQueueDialog(),
      );
    }
    return openQueue == true;
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 28),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 26, 24, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 68,
              height: 68,
              decoration: BoxDecoration(
                color: iconBgColor,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 34, color: iconColor),
            ),
            const SizedBox(height: 18),
            Text(
              title,
              textAlign: TextAlign.center,
              style: AppTextStyles.greeting.copyWith(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: const Color(0xFF1E293B),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              message,
              textAlign: TextAlign.center,
              style: AppTextStyles.cardSubtitle.copyWith(
                fontSize: 13.5,
                color: const Color(0xFF64748B),
                height: 1.45,
              ),
            ),
            const SizedBox(height: 22),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(context, false),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
                ),
                child: Text(
                  buttonText,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                ),
              ),
            ),
            if (showQueueButton) ...[
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text(
                  'Lihat Antrean Perubahan',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
