import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:agroplan/data/services/fcm_service.dart';
import 'package:agroplan/domain/models/push_notification_message.dart';
import 'package:agroplan/ui/core/theme/app_colors.dart';
import 'package:agroplan/ui/core/theme/app_text_styles.dart';
import 'package:agroplan/ui/lahan/view_models/siklus_provider.dart';
import 'package:agroplan/ui/notifikasi/widgets/pusat_notifikasi_screen.dart';
import 'package:agroplan/ui/perawatan/widgets/jadwal_list_screen.dart';

/// Bottom sheet ringkasan notifikasi dan tombol uji pengingat pada Beranda.
void showHomeNotifikasiSheet(BuildContext context) {
  final siklusAktif = context
      .read<SiklusProvider>()
      .siklusList
      .where((s) => s.isBerjalan && (s.isJadwalTanamHariIni || s.isRencanaTanamMendatang))
      .toList()
    ..sort((a, b) => a.tanggalRencanaTanam.compareTo(b.tanggalRencanaTanam));

  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.divider,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: const BoxDecoration(
                    color: AppColors.chipGreenBg,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.notifications_active_rounded,
                    color: AppColors.primary,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Pusat Notifikasi HP', style: AppTextStyles.sectionTitle.copyWith(fontSize: 17)),
                      Text(
                        'Pengingat rencana tanam & perawatan',
                        style: AppTextStyles.cardSubtitle.copyWith(fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (siklusAktif.isNotEmpty) ...[
              Text(
                'Pengingat Rencana Tanam (${siklusAktif.length})',
                style: AppTextStyles.cardTitle.copyWith(fontSize: 13.5),
              ),
              const SizedBox(height: 8),
              ...siklusAktif.take(2).map(
                (s) => Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: s.isJadwalTanamHariIni
                        ? Colors.orange.withValues(alpha: 0.1)
                        : AppColors.chipGreenBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: (s.isJadwalTanamHariIni ? Colors.orange : AppColors.primary)
                          .withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        s.isJadwalTanamHariIni
                            ? Icons.notifications_active
                            : Icons.event_available_outlined,
                        color: s.isJadwalTanamHariIni ? Colors.orange.shade800 : AppColors.primary,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${s.komoditas} • ${s.namaLahan}', style: AppTextStyles.cardTitle.copyWith(fontSize: 13)),
                            Text(
                              s.isJadwalTanamHariIni
                                  ? 'Jadwal tanam HARI INI (${s.formattedTanggalTanam})'
                                  : 'Terjadwal ${s.formattedTanggalTanam} (H-${s.hariMenujuTanam})',
                              style: AppTextStyles.cardSubtitle.copyWith(fontSize: 11.5),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ] else ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.primaryNav.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.info_outline_rounded, color: AppColors.primary, size: 22),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Notifikasi rencana tanam & jatuh tempo akan muncul otomatis di Status Bar dan Laci Notifikasi HP Anda.',
                        style: AppTextStyles.cardSubtitle.copyWith(fontSize: 12.5, color: AppColors.textPrimary),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              icon: const Icon(Icons.notifications_outlined, size: 18),
              label: const Text('Lihat Semua Pengingat Tanam & Perawatan', style: TextStyle(fontWeight: FontWeight.bold)),
              onPressed: () {
                Navigator.pop(ctx);
                Navigator.push(context, MaterialPageRoute(builder: (_) => const PusatNotifikasiScreen()));
              },
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primary,
                side: const BorderSide(color: AppColors.primary),
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              icon: const Icon(Icons.send_rounded, size: 18),
              label: Text(
                siklusAktif.isNotEmpty
                    ? 'Kirim pengingat percobaan "${siklusAktif.first.komoditas}"'
                    : 'Kirim pengingat percobaan',
              ),
              onPressed: () async {
                final first = siklusAktif.isNotEmpty ? siklusAktif.first : null;
                final res = await FcmService.kirimNotifikasiUjiViaBackend(
                  type: PushNotificationType.planting,
                  idLahan: first?.idLahan,
                  idSiklus: first?.idSiklus,
                  title: first != null ? 'Pengingat Rencana Tanam: ${first.komoditas}' : 'Pengingat Tanam AgroPlan',
                  body: first != null
                      ? 'Rencana tanam ${first.komoditas} di ${first.namaLahan} (${first.formattedTanggalTanam}).'
                      : 'Ini adalah pengingat percobaan dari AgroPlan.',
                );
                if (ctx.mounted) {
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(res.message),
                      backgroundColor: res.success ? AppColors.primary : AppColors.error,
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                }
              },
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primary,
                side: BorderSide(color: AppColors.primary.withValues(alpha: 0.45)),
                minimumSize: const Size.fromHeight(46),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              icon: const Icon(Icons.calendar_month_outlined, size: 18),
              label: const Text('Buka Jadwal Perawatan Lengkap'),
              onPressed: () {
                Navigator.pop(ctx);
                Navigator.push(context, MaterialPageRoute(builder: (_) => const JadwalListScreen()));
              },
            ),
          ],
        ),
      ),
    ),
  );
}
