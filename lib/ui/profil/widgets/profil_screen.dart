import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:agroplan/data/services/fcm_service.dart';
import 'package:agroplan/ui/auth/view_models/auth_provider.dart';
import 'package:agroplan/ui/core/theme/app_colors.dart';
import 'package:agroplan/ui/core/theme/app_spacing.dart';
import 'package:agroplan/ui/core/theme/app_text_styles.dart';
import 'package:agroplan/ui/lahan/view_models/lahan_provider.dart';
import 'package:agroplan/ui/lahan/view_models/siklus_provider.dart';
import 'package:agroplan/ui/laporan/view_models/laporan_provider.dart';
import 'package:agroplan/ui/notifikasi/widgets/pusat_notifikasi_screen.dart';
import 'package:agroplan/ui/perawatan/view_models/panen_provider.dart';
import 'package:agroplan/ui/perawatan/view_models/perawatan_provider.dart';

/// Layar Profil Petani AgroPlan.
/// Menampilkan identitas akun aktif, ringkasan budidaya, status FCM,
/// serta aksi keluar (Logout) yang membersihkan state lokal dan melepas FID perangkat.
class ProfilScreen extends StatelessWidget {
  const ProfilScreen({super.key});

  Future<void> _konfirmasiLogout(BuildContext context) async {
    final setuju = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Keluar dari Akun?'),
        content: const Text(
          'Anda akan keluar dari sesi saat ini dan pengingat push notification perangkat akan dilepas dari akun ini.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );

    if (setuju != true || !context.mounted) return;

    // Bersihkan seluruh state data pengguna agar tidak bocor saat berganti akun
    context.read<LahanProvider>().clearData();
    context.read<SiklusProvider>().clearData();
    context.read<LaporanProvider>().clearData();
    context.read<PerawatanProvider>().clearData();
    context.read<PanenProvider>().clearData();
    context.read<AuthProvider>().logout();

    Navigator.of(context).pushNamedAndRemoveUntil('/login', (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final lahanCount = context.watch<LahanProvider>().lahanList.length;
    final siklusAktifCount = context
        .watch<SiklusProvider>()
        .siklusList
        .where((s) => s.isBerjalan)
        .length;
    final panenCount = context.watch<PanenProvider>().totalPanenCount;

    final nama = (auth.userName != null && auth.userName!.trim().isNotEmpty)
        ? auth.userName!.trim()
        : 'Petani AgroPlan';
    final email = (auth.userEmail != null && auth.userEmail!.trim().isNotEmpty)
        ? auth.userEmail!.trim()
        : 'Belum masuk akun';
    final initial = nama.substring(0, 1).toUpperCase();

    return Scaffold(
      backgroundColor: AppColors.homeBackground,
      appBar: AppBar(
        title: Text(
          'Profil Petani',
          style: AppTextStyles.sectionTitle.copyWith(fontSize: 18),
        ),
        backgroundColor: Colors.white,
        foregroundColor: AppColors.textPrimary,
        elevation: 0.5,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screenPadding,
          AppSpacing.p16,
          AppSpacing.screenPadding,
          100,
        ),
        children: [
          // Kartu Identitas Petani
          Container(
            padding: const EdgeInsets.all(AppSpacing.p16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: AppSpacing.roundedCard,
              border: Border.all(color: AppColors.divider),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 30,
                  backgroundColor: AppColors.primary,
                  child: Text(
                    initial,
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        nama,
                        style: AppTextStyles.cardTitle.copyWith(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        email,
                        style: AppTextStyles.cardSubtitle.copyWith(fontSize: 13),
                      ),
                      if (auth.userPhone != null &&
                          auth.userPhone!.trim().isNotEmpty &&
                          auth.userPhone!.trim() != '-') ...[
                        const SizedBox(height: 2),
                        Text(
                          auth.userPhone!.trim(),
                          style: AppTextStyles.cardSubtitle.copyWith(fontSize: 12),
                        ),
                      ],
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.chipGreenBg,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              auth.isAuthenticated ? 'Akun Petani Aktif' : 'Mode Tamu',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                          if (auth.isAuthenticated && auth.authProviderName == 'google')
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFEEF2FF),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Text(
                                'Google',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF1D4ED8),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.p16),

          // Ringkasan Budidaya
          Row(
            children: [
              Expanded(child: _statBox('Lahan', '$lahanCount', Icons.yard_outlined)),
              const SizedBox(width: 10),
              Expanded(
                child: _statBox('Siklus Aktif', '$siklusAktifCount', Icons.spa_outlined),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _statBox('Panen', '$panenCount', Icons.inventory_2_outlined),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.p16),

          // Kartu Pengaturan & Sinkronisasi
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: AppSpacing.roundedCard,
              border: Border.all(color: AppColors.divider),
            ),
            child: Column(
              children: [
                ValueListenableBuilder<String?>(
                  valueListenable: FcmService.currentFidNotifier,
                  builder: (context, fid, _) {
                    final active = fid != null && fid.isNotEmpty;
                    return ListTile(
                      leading: Icon(
                        active
                            ? Icons.notifications_active_outlined
                            : Icons.notifications_none_outlined,
                        color: AppColors.primary,
                      ),
                      title: const Text(
                        'Pusat Notifikasi & Status FCM',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        active
                            ? 'Perangkat terdaftar (FID aktif)'
                            : 'Ketuk untuk melihat status & menyalin FID',
                        style: const TextStyle(fontSize: 12),
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const PusatNotifikasiScreen(),
                          ),
                        );
                      },
                    );
                  },
                ),
                const Divider(height: 1, color: AppColors.divider),
                ListTile(
                  leading: const Icon(Icons.sync_rounded, color: AppColors.primary),
                  title: const Text(
                    'Muat Ulang Data Server',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'Sinkronkan ulang lahan, siklus, laporan, jadwal, dan panen',
                    style: TextStyle(fontSize: 12),
                  ),
                  onTap: () async {
                    final authProv = context.read<AuthProvider>();
                    final lahanProv = context.read<LahanProvider>();
                    final siklusProv = context.read<SiklusProvider>();
                    final laporanProv = context.read<LaporanProvider>();
                    final perawatanProv = context.read<PerawatanProvider>();
                    final panenProv = context.read<PanenProvider>();
                    await Future.wait([
                      authProv.refreshProfile(),
                      lahanProv.loadDaftarLahan(),
                      siklusProv.loadDaftarSiklus(),
                      laporanProv.loadDaftarLaporan(),
                      perawatanProv.loadJadwalDariApi(),
                      panenProv.loadRiwayatPanen(),
                    ]);
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Sinkronisasi data selesai.'),
                        backgroundColor: AppColors.primary,
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.p20),

          // Tombol Keluar (Logout)
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.error,
                side: const BorderSide(color: AppColors.error),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.logout_rounded),
              label: const Text(
                'Keluar dari Akun',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
              ),
              onPressed: () => _konfirmasiLogout(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _statBox(String label, String value, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: AppSpacing.roundedCard,
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        children: [
          Icon(icon, color: AppColors.primary, size: 22),
          const SizedBox(height: 6),
          Text(
            value,
            style: AppTextStyles.sectionTitle.copyWith(fontSize: 18),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: AppTextStyles.cardSubtitle.copyWith(fontSize: 11.5),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
