import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:agroplan/data/services/fcm_service.dart';
import 'package:agroplan/domain/models/push_notification_message.dart';
import 'package:agroplan/domain/models/siklus_tanam.dart';
import 'package:agroplan/ui/core/theme/app_colors.dart';
import 'package:agroplan/ui/core/theme/app_spacing.dart';
import 'package:agroplan/ui/core/theme/app_text_styles.dart';
import 'package:agroplan/ui/lahan/view_models/siklus_provider.dart';
import 'package:agroplan/ui/lahan/widgets/daftar_siklus_screen.dart';
import 'package:agroplan/ui/lahan/widgets/tambah_siklus_screen.dart';
import 'package:agroplan/ui/perawatan/view_models/perawatan_provider.dart';
import 'package:agroplan/ui/perawatan/widgets/jadwal_list_screen.dart';

/// Layar Pusat Notifikasi AgroPlan berbasis Firebase Cloud Messaging (FCM).
/// Menampilkan status izin, Firebase Installation ID (FID) + tombol salin,
/// riwayat notifikasi push yang diterima, serta ringkasan pengingat rencana tanam dan perawatan.
class PusatNotifikasiScreen extends StatefulWidget {
  const PusatNotifikasiScreen({super.key});

  @override
  State<PusatNotifikasiScreen> createState() => _PusatNotifikasiScreenState();
}

class _PusatNotifikasiScreenState extends State<PusatNotifikasiScreen> {
  List<PushNotificationMessage> _riwayatBackend = const [];
  bool _isLoadingRiwayat = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadRiwayatBackend();
    });
  }

  Future<void> _loadRiwayatBackend() async {
    if (!mounted) return;
    setState(() => _isLoadingRiwayat = true);
    final list = await FcmService.fetchRiwayatNotifikasi();
    if (!mounted) return;
    setState(() {
      _riwayatBackend = list;
      _isLoadingRiwayat = false;
    });
  }

  Future<void> _kirimUjiFcm({
    required String type,
    int? idLahan,
    int? idSiklus,
    int? idJadwal,
    String? title,
    String? body,
  }) async {
    final res = await FcmService.kirimNotifikasiUjiViaBackend(
      type: type,
      idLahan: idLahan,
      idSiklus: idSiklus,
      idJadwal: idJadwal,
      title: title,
      body: body,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(res.message),
        backgroundColor: res.success ? AppColors.primary : AppColors.error,
        behavior: SnackBarBehavior.floating,
      ),
    );
    if (res.success) {
      await _loadRiwayatBackend();
    }
  }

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
        onRefresh: () async {
          await siklusProvider.loadDaftarSiklus();
          await _loadRiwayatBackend();
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenPadding,
            AppSpacing.p16,
            AppSpacing.screenPadding,
            100,
          ),
          children: [
            // Banner Status FCM, Status Izin, & Firebase Installation ID (FID)
            ValueListenableBuilder<AuthorizationStatus>(
              valueListenable: FcmService.permissionStatusNotifier,
              builder: (context, authStatus, _) {
                return ValueListenableBuilder<String?>(
                  valueListenable: FcmService.currentFidNotifier,
                  builder: (context, fid, _) {
                    final isRegistered = fid != null && fid.isNotEmpty;
                    final statusIzinText = switch (authStatus) {
                      AuthorizationStatus.authorized => 'Diizinkan (authorized)',
                      AuthorizationStatus.provisional => 'Sementara (provisional)',
                      AuthorizationStatus.denied => 'Ditolak (denied)',
                      AuthorizationStatus.deniedPermanently =>
                        'Ditolak permanen (deniedPermanently)',
                      AuthorizationStatus.notDetermined =>
                        FcmService.isFirebaseReady
                            ? 'Belum ditentukan'
                            : 'Menunggu konfigurasi Firebase',
                    };

                    return Container(
                      padding: const EdgeInsets.all(AppSpacing.p14),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.08),
                        borderRadius: AppSpacing.roundedCard,
                        border: Border.all(
                          color: AppColors.primary.withValues(alpha: 0.25),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                isRegistered
                                    ? Icons.cloud_done_outlined
                                    : Icons.notifications_active_outlined,
                                color: AppColors.primary,
                                size: 22,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      isRegistered
                                          ? 'Push Notification FCM Aktif'
                                          : 'Pengingat Otomatis Berbasis FCM',
                                      style: AppTextStyles.cardTitle.copyWith(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.primary,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      'Status Izin: $statusIzinText',
                                      style: AppTextStyles.cardSubtitle.copyWith(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      isRegistered
                                          ? 'Perangkat terdaftar dengan Firebase Installation ID (FID). Pengingat dikirim otomatis oleh server atau dapat diuji melalui Firebase Console.'
                                          : 'Pengingat rencana tanam, laporan kondisi lahan, dan jadwal perawatan dijadwalkan & dikirim melalui Firebase Cloud Messaging.',
                                      style: AppTextStyles.cardSubtitle.copyWith(
                                        fontSize: 12,
                                        color: AppColors.textPrimary,
                                        height: 1.4,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: AppColors.divider),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Firebase Installation ID (FID):',
                                  style: AppTextStyles.cardSubtitle.copyWith(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                SelectableText(
                                  isRegistered
                                      ? fid
                                      : 'Belum tersedia (menunggu registrasi FCM)',
                                  style: const TextStyle(
                                    fontFamily: 'monospace',
                                    fontSize: 11.5,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.primary,
                                side: const BorderSide(color: AppColors.primary),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                padding: const EdgeInsets.symmetric(vertical: 8),
                              ),
                              icon: const Icon(Icons.copy_rounded, size: 15),
                              label: const Text(
                                'Salin Installation ID',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              onPressed: isRegistered
                                  ? () async {
                                      await Clipboard.setData(
                                        ClipboardData(text: fid),
                                      );
                                      if (!context.mounted) return;
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'Firebase Installation ID berhasil disalin ke clipboard.',
                                          ),
                                          backgroundColor: AppColors.primary,
                                          behavior: SnackBarBehavior.floating,
                                        ),
                                      );
                                    }
                                  : null,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
            const SizedBox(height: AppSpacing.p20),

            // ═══════ NOTIFIKASI PUSH MASUK & RIWAYAT FCM ═══════
            ValueListenableBuilder<List<PushNotificationMessage>>(
              valueListenable: FcmService.foregroundNotifications,
              builder: (context, fgList, _) {
                final combined = <PushNotificationMessage>[...fgList];
                final seen = fgList.map((e) => e.dedupSignature).toSet();
                for (final item in _riwayatBackend) {
                  if (seen.add(item.dedupSignature)) {
                    combined.add(item);
                  }
                }

                if (combined.isEmpty && !_isLoadingRiwayat) {
                  return const SizedBox.shrink();
                }

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildSectionHeader(
                      'Riwayat Push Notification FCM',
                      badgeCount: combined.length,
                      badgeColor: const Color(0xFF019484),
                    ),
                    const SizedBox(height: AppSpacing.p10),
                    if (_isLoadingRiwayat && combined.isEmpty)
                      const Center(
                        child: Padding(
                          padding: EdgeInsets.all(12),
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      )
                    else
                      ...combined.take(10).map(
                            (notif) => Padding(
                              padding: const EdgeInsets.only(bottom: AppSpacing.p10),
                              child: _buildPushHistoryCard(context, notif),
                            ),
                          ),
                    const SizedBox(height: AppSpacing.p12),
                  ],
                );
              },
            ),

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
                          builder: (_) => JadwalListScreen(
                            highlightedJadwalId: jadwal.id,
                          ),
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

  Widget _buildPushHistoryCard(
    BuildContext context,
    PushNotificationMessage notif,
  ) {
    final IconData icon;
    final Color color;
    switch (notif.type) {
      case PushNotificationType.planting:
        icon = Icons.spa_outlined;
        color = AppColors.primary;
        break;
      case PushNotificationType.conditionReport:
        icon = Icons.assignment_outlined;
        color = Colors.orange.shade800;
        break;
      case PushNotificationType.maintenance:
        icon = Icons.agriculture_outlined;
        color = const Color(0xFF019484);
        break;
      default:
        icon = Icons.notifications_none_rounded;
        color = AppColors.primary;
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: AppSpacing.roundedCard,
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: ListTile(
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: color, size: 20),
        ),
        title: Text(
          notif.title,
          style: AppTextStyles.cardTitle.copyWith(fontSize: 13.5),
        ),
        subtitle: Text(
          notif.body,
          style: AppTextStyles.cardSubtitle.copyWith(fontSize: 12),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: const Icon(
          Icons.arrow_forward_ios,
          size: 13,
          color: AppColors.textSecondary,
        ),
        onTap: () {
          FcmService.handleOpenedNotificationMessage(notif);
        },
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
    final statusBadgeText =
        isHariIni ? 'Hari Ini!' : 'H-${siklus.hariMenujuTanam} Tanam';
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
                ? 'Hari ini (${siklus.formattedTanggalTanam}) adalah tanggal rencana penanaman ${siklus.komoditas}. Pengingat push FCM dijadwalkan oleh server.'
                : 'Pengingat push FCM akan dikirim otomatis oleh server pada ${siklus.formattedTanggalTanam} (zona waktu Asia/Jakarta).',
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
                    'Uji Push FCM via Server',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                  onPressed: () => _kirimUjiFcm(
                    type: PushNotificationType.planting,
                    idLahan: siklus.idLahan,
                    idSiklus: siklus.idSiklus,
                    title: 'Pengingat Rencana Tanam: ${siklus.komoditas}',
                    body:
                        'Rencana tanam ${siklus.komoditas} di ${siklus.namaLahan} (${siklus.formattedTanggalTanam}).',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              TextButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => DaftarSiklusScreen(
                        highlightedSiklusId: siklus.idSiklus,
                      ),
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
            'Buat siklus tanam baru dan tentukan tanggal rencana tanamnya agar server menjadwalkan pengingat FCM otomatis.',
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
