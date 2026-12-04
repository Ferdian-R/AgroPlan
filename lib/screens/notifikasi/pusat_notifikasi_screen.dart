import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/siklus_tanam.dart';
import '../../providers/perawatan_provider.dart';
import '../../providers/siklus_provider.dart';
import '../../services/notification_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';
import '../lahan/daftar_siklus_screen.dart';
import '../lahan/tambah_siklus_screen.dart';
import '../perawatan/jadwal_list_screen.dart';

/// Layar Pusat Notifikasi AgroPlan (Modul 1: FR-06 & Modul 3: FR-19).
/// Menampilkan daftar pengingat tanggal rencana tanam yang jatuh tempo hari ini
/// maupun yang telah dijadwalkan untuk siklus tanam mendatang, serta pengingat perawatan.
class PusatNotifikasiScreen extends StatelessWidget {
  const PusatNotifikasiScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final siklusProvider = context.watch<SiklusProvider>();
    final perawatanProvider = context.watch<PerawatanProvider>();

    final siklusAktif = siklusProvider.siklusList.where((s) => s.isBerjalan).toList();
    final tanamHariIni =
        siklusAktif.where((s) => s.isJadwalTanamHariIni).toList();
    final tanamMendatang =
        siklusAktif.where((s) => s.isRencanaTanamMendatang).toList()
          ..sort(
            (a, b) => a.tanggalRencanaTanam.compareTo(b.tanggalRencanaTanam),
          );
    final jadwalJatuhTempo = perawatanProvider.jadwalJatuhTempo;

    final totalPengingatTanam = tanamHariIni.length + tanamMendatang.length;

    return Scaffold(
      backgroundColor: AppColors.homeBackground,
      appBar: AppBar(
        title: Text(
          'Pusat Notifikasi',
          style: AppTextStyles.sectionTitle.copyWith(fontSize: 18),
        ),
        backgroundColor: Colors.white,
        foregroundColor: AppColors.textPrimary,
        elevation: 0.5,
        actions: [
          if (totalPengingatTanam > 0)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.chipGreenBg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '$totalPengingatTanam Aktif',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: () => siklusProvider.loadDaftarSiklus(),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenPadding,
            AppSpacing.p16,
            AppSpacing.screenPadding,
            100,
          ),
          children: [
            // Banner Info Pengingat Otomatis FR-06
            Container(
              padding: const EdgeInsets.all(AppSpacing.p14),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.08),
                borderRadius: AppSpacing.roundedCard,
                border: Border.all(
                  color: AppColors.primary.withValues(alpha: 0.25),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.notifications_active_outlined,
                    color: AppColors.primary,
                    size: 22,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Pengingat tanam dikirim otomatis ke perangkat Anda pada tanggal rencana tanam pukul 07:00 (dan pengingat persiapan H-1 pukul 19:00).',
                      style: AppTextStyles.cardSubtitle.copyWith(
                        fontSize: 12.5,
                        color: AppColors.textPrimary,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.p20),

            // ═══════ BAGIAN 1: JADWAL TANAM HARI INI ═══════
            if (tanamHariIni.isNotEmpty) ...[
              _buildSectionHeader(
                'Pengingat Tanam Hari Ini',
                badgeCount: tanamHariIni.length,
                badgeColor: AppColors.badgeRed,
              ),
              const SizedBox(height: AppSpacing.p10),
              ...tanamHariIni.map(
                (siklus) => Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.p12),
                  child: _buildPengingatTanamCard(
                    context,
                    siklus,
                    isHariIni: true,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.p12),
            ],

            // ═══════ BAGIAN 2: RENCANA TANAM MENDATANG (TERJADWAL) ═══════
            _buildSectionHeader(
              'Rencana Tanam Terjadwal',
              badgeCount: tanamMendatang.length,
              badgeColor: AppColors.primary,
            ),
            const SizedBox(height: AppSpacing.p10),
            if (tanamMendatang.isEmpty && tanamHariIni.isEmpty)
              _buildEmptyTanamCard(context)
            else if (tanamMendatang.isEmpty)
              Container(
                padding: const EdgeInsets.all(AppSpacing.p14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: AppSpacing.roundedCard,
                  border: Border.all(color: AppColors.divider),
                ),
                child: Text(
                  'Belum ada rencana tanam mendatang lainnya.',
                  style: AppTextStyles.cardSubtitle.copyWith(fontSize: 13),
                ),
              )
            else
              ...tanamMendatang.map(
                (siklus) => Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.p12),
                  child: _buildPengingatTanamCard(
                    context,
                    siklus,
                    isHariIni: false,
                  ),
                ),
              ),

            const SizedBox(height: AppSpacing.p20),

            // ═══════ BAGIAN 3: PENGINGAT PERAWATAN JATUH TEMPO (FR-19) ═══════
            _buildSectionHeader(
              'Perawatan Jatuh Tempo',
              badgeCount: jadwalJatuhTempo.length,
              badgeColor: Colors.orange.shade700,
            ),
            const SizedBox(height: AppSpacing.p10),
            if (jadwalJatuhTempo.isEmpty)
              Container(
                padding: const EdgeInsets.all(AppSpacing.p14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: AppSpacing.roundedCard,
                  border: Border.all(color: AppColors.divider),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.check_circle_outline,
                      color: AppColors.primary,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Tidak ada jadwal perawatan yang terlewat atau jatuh tempo hari ini.',
                        style: AppTextStyles.cardSubtitle.copyWith(fontSize: 13),
                      ),
                    ),
                  ],
                ),
              )
            else
              ...jadwalJatuhTempo.map(
                (jadwal) => Container(
                  margin: const EdgeInsets.only(bottom: AppSpacing.p10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: AppSpacing.roundedCard,
                    border: Border.all(
                      color: Colors.orange.withValues(alpha: 0.4),
                    ),
                  ),
                  child: ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.orange.withValues(alpha: 0.12),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.agriculture_outlined,
                        color: Colors.orange.shade800,
                        size: 20,
                      ),
                    ),
                    title: Text(
                      jadwal.namaKegiatan,
                      style: AppTextStyles.cardTitle.copyWith(fontSize: 14),
                    ),
                    subtitle: Text(
                      '${jadwal.namaLahan} • Segera laksanakan',
                      style: AppTextStyles.cardSubtitle.copyWith(fontSize: 12),
                    ),
                    trailing: const Icon(
                      Icons.arrow_forward_ios,
                      size: 14,
                      color: AppColors.textSecondary,
                    ),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const JadwalListScreen(),
                        ),
                      );
                    },
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(
    String title, {
    required int badgeCount,
    required Color badgeColor,
  }) {
    return Row(
      children: [
        Text(
          title,
          style: AppTextStyles.sectionTitle.copyWith(fontSize: 16),
        ),
        if (badgeCount > 0) ...[
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: badgeColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '$badgeCount',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: badgeColor,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildPengingatTanamCard(
    BuildContext context,
    SiklusTanam siklus, {
    required bool isHariIni,
  }) {
    final info = NotificationService.getInfoPengingat(siklus.idSiklus);
    final statusBadgeText = isHariIni
        ? 'Hari Ini!'
        : 'H-${siklus.hariMenujuTanam} Tanam';
    final statusColor = isHariIni ? Colors.orange.shade800 : AppColors.primary;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.p16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: AppSpacing.roundedCard,
        border: Border.all(
          color: statusColor.withValues(alpha: isHariIni ? 0.45 : 0.25),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isHariIni
                      ? Icons.notifications_active
                      : Icons.event_available_outlined,
                  color: statusColor,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Rencana Tanam ${siklus.komoditas}',
                      style: AppTextStyles.cardTitle.copyWith(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      siklus.namaLahan,
                      style: AppTextStyles.cardSubtitle.copyWith(
                        fontSize: 12.5,
                        color: AppColors.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: statusColor,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  statusBadgeText,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            isHariIni
                ? 'Hari ini (${siklus.formattedTanggalTanam}) adalah tanggal rencana penanaman ${siklus.komoditas}. Segera mulai penanaman di ${siklus.namaLahan}.'
                : 'Notifikasi pengingat dijadwalkan pada ${siklus.formattedTanggalTanam} pukul 07:00${info?.jadwalNotifikasiHMin1 != null ? ' dan H-1 pukul 19:00' : ''}.',
            style: AppTextStyles.cardSubtitle.copyWith(
              fontSize: 12.5,
              color: AppColors.textPrimary,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    side: const BorderSide(color: AppColors.primary),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                  ),
                  icon: const Icon(Icons.send_rounded, size: 15),
                  label: const Text(
                    'Kirim Pengingat ke HP',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                  onPressed: () async {
                    await NotificationService.kirimNotifikasiRencanaTanam(
                      idSiklus: siklus.idSiklus,
                      komoditas: siklus.komoditas,
                      namaLahan: siklus.namaLahan,
                      tanggalFormatted: siklus.formattedTanggalTanam,
                    );
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'Pengingat tanam ${siklus.komoditas} dikirim ke status bar HP!',
                          ),
                          backgroundColor: AppColors.primary,
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    }
                  },
                ),
              ),
              const SizedBox(width: 8),
              TextButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const DaftarSiklusScreen(),
                    ),
                  );
                },
                child: const Text(
                  'Lihat Siklus',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyTanamCard(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.p20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: AppSpacing.roundedCard,
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: AppColors.chipGreenBg,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.event_note_outlined,
              color: AppColors.primary,
              size: 28,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Belum Ada Pengingat Rencana Tanam',
            style: AppTextStyles.cardTitle.copyWith(fontSize: 15),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Text(
            'Buat siklus tanam baru dan tentukan tanggal rencana tanamnya untuk menerima pengingat otomatis.',
            style: AppTextStyles.cardSubtitle.copyWith(fontSize: 12.5),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Mulai Siklus Tanam'),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const TambahSiklusScreen(),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
