import 'package:flutter/material.dart';
import 'package:agroplan/data/services/api_cache_service.dart';
import 'package:agroplan/data/services/offline_manager.dart';
import 'package:agroplan/ui/core/widgets/offline_queue_dialog.dart';
import 'package:provider/provider.dart';
import 'package:agroplan/data/services/fcm_service.dart';
import 'package:agroplan/ui/auth/view_models/auth_provider.dart';
import 'package:agroplan/ui/core/theme/app_colors.dart';
import 'package:agroplan/ui/core/theme/app_text_styles.dart';
import 'package:agroplan/ui/lahan/view_models/lahan_provider.dart';
import 'package:agroplan/ui/lahan/view_models/siklus_provider.dart';
import 'package:agroplan/ui/laporan/view_models/laporan_provider.dart';
import 'package:agroplan/ui/perawatan/view_models/panen_provider.dart';
import 'package:agroplan/ui/perawatan/view_models/perawatan_provider.dart';

class ProfilScreen extends StatefulWidget {
  const ProfilScreen({super.key});

  @override
  State<ProfilScreen> createState() => _ProfilScreenState();
}

class _ProfilScreenState extends State<ProfilScreen> {
  bool _refreshing = false;

  Future<void> _refresh() async {
    if (_refreshing) return;
    setState(() => _refreshing = true);
    final auth = context.read<AuthProvider>();
    final lahan = context.read<LahanProvider>();
    final siklus = context.read<SiklusProvider>();
    final laporan = context.read<LaporanProvider>();
    final perawatan = context.read<PerawatanProvider>();
    final panen = context.read<PanenProvider>();
    try {
      final results = await Future.wait([
        auth.refreshProfile(),
        lahan.loadDaftarLahan().then((_) => lahan.errorMessage == null),
        siklus.loadDaftarSiklus().then((_) => siklus.errorMessage == null),
        laporan.loadDaftarLaporan().then((_) => laporan.errorMessage == null),
        perawatan.loadJadwalDariApi().then((_) => perawatan.errorMessage == null),
        panen.loadRiwayatPanen().then((_) => panen.errorMessage == null),
      ]);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(results.every((ok) => ok)
            ? 'Data akun dan lahan telah diperbarui.'
            : 'Sebagian data belum dapat dimuat. Periksa koneksi Anda.'),
        behavior: SnackBarBehavior.floating,
      ));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Data belum dapat dimuat. Periksa koneksi Anda.'),
        behavior: SnackBarBehavior.floating,
      ));
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  Future<void> _logout() async {
    final offline = context.read<OfflineManager?>();
    final pending = offline?.pendingCount ?? 0;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Keluar dari akun?'),
        content: Text(pending > 0
          ? 'Ada $pending perubahan belum terkirim. Data tetap tersimpan di HP dan hanya dapat dikirim setelah Anda masuk lagi dengan akun ini.'
          : 'Anda akan keluar dari sesi ini dan pengingat perangkat akan dilepas dari akun.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Batal')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await offline?.activate(null);
    if (!mounted) return;
    context.read<CachedApiService?>()?.setAccount(null);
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
    final nama = auth.userName?.trim().isNotEmpty == true ? auth.userName!.trim() : 'Petani AgroPlan';
    final email = auth.userEmail?.trim().isNotEmpty == true ? auth.userEmail!.trim() : 'Belum tersedia';
    final phone = auth.userPhone?.trim();
    final counts = [
      context.watch<LahanProvider>().lahanList.length,
      context.watch<SiklusProvider>().siklusList.where((s) => s.isBerjalan).length,
      context.watch<PanenProvider>().totalPanenCount,
    ];
    return Scaffold(
      backgroundColor: AppColors.homeBackground,
      appBar: AppBar(
        backgroundColor: AppColors.homeBackground,
        elevation: 0,
        title: Text('Profil Saya', style: AppTextStyles.sectionTitle),
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 112),
          children: [
            _identity(nama, email, auth.isAuthenticated, auth.authProviderName == 'google'),
            const SizedBox(height: 24),
            _heading('Ringkasan budidaya', 'Perjalanan tanam Anda dalam satu tempat'),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: _stat('Lahan', counts[0], Icons.landscape_outlined, '/daftar-lahan')),
              const SizedBox(width: 8),
              Expanded(child: _stat('Siklus aktif', counts[1], Icons.eco_outlined, '/daftar-siklus')),
              const SizedBox(width: 8),
              Expanded(child: _stat('Panen', counts[2], Icons.agriculture_outlined, '/riwayat-panen')),
            ]),
            const SizedBox(height: 24),
            _heading('Informasi akun', 'Data yang terhubung dengan akun Anda'),
            const SizedBox(height: 12),
            _card(children: [
              _info(Icons.person_outline_rounded, 'Nama', nama),
              _divider(),
              _info(Icons.alternate_email_rounded, 'Email', email),
              _divider(),
              _info(Icons.phone_outlined, 'Nomor telepon', phone == null || phone.isEmpty || phone == '-' ? 'Belum ditambahkan' : phone),
              _divider(),
              _info(Icons.verified_user_outlined, 'Metode masuk', auth.authProviderName == 'google' ? 'Akun Google' : 'Email dan kata sandi'),
            ]),
            const SizedBox(height: 24),
            _heading('Akses cepat', 'Kelola aktivitas pertanian Anda'),
            const SizedBox(height: 12),
            _card(children: [
              ValueListenableBuilder<String?>(
                valueListenable: FcmService.currentFidNotifier,
                builder: (context, fid, _) => _action(
                  Icons.notifications_none_rounded, 'Pusat notifikasi',
                  fid?.isNotEmpty == true ? 'Perangkat terdaftar' : 'Lihat pengingat dan status perangkat',
                  () => Navigator.pushNamed(context, '/notifikasi'),
                ),
              ),
              _divider(),
              _action(Icons.article_outlined, 'Laporan kondisi', 'Lihat catatan kondisi lahan', () => Navigator.pushNamed(context, '/laporan-kondisi')),
              _divider(),
              _action(Icons.sync_rounded, 'Muat ulang data', _refreshing ? 'Memperbarui data...' : 'Perbarui data dari server', _refreshing ? null : _refresh),
            ]),
            const SizedBox(height: 24),
              OutlinedButton.icon(
                onPressed: () => showDialog<void>(context: context, builder: (_) => const OfflineQueueDialog()),
                icon: const Icon(Icons.sync),
                label: const Text('Perubahan di HP'),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
              onPressed: _logout,
              icon: const Icon(Icons.logout_rounded, size: 20),
              label: const Text('Keluar dari akun'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.error,
                side: BorderSide(color: AppColors.error.withValues(alpha: 0.45)),
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
            ),
            const SizedBox(height: 18),
            Center(child: Text('AgroPlan · Sahabat rencana tanam Anda', style: AppTextStyles.cardSubtitle.copyWith(fontSize: 11))),
          ],
        ),
      ),
    );
  }

  Widget _identity(String name, String email, bool active, bool google) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(22),
    decoration: BoxDecoration(
      gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF104D37), Color(0xFF287657)]),
      borderRadius: BorderRadius.circular(24),
      boxShadow: [BoxShadow(color: AppColors.primary.withValues(alpha: 0.18), blurRadius: 20, offset: const Offset(0, 8))],
    ),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Container(
          width: 64, height: 64,
          decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.white.withValues(alpha: 0.25))),
          child: Center(child: Text(name.characters.first.toUpperCase(), style: const TextStyle(color: Colors.white, fontSize: 27, fontWeight: FontWeight.w800))),
        ),
        const Spacer(),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(30)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.eco_outlined, size: 14, color: Color(0xFFD4F5D7)),
            const SizedBox(width: 5),
            Text(active ? 'AKUN PETANI' : 'TAMU', style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 0.6)),
          ]),
        ),
      ]),
      const SizedBox(height: 22),
      Text(name, style: AppTextStyles.sectionTitle.copyWith(color: Colors.white, fontSize: 22)),
      const SizedBox(height: 5),
      Text(email, style: const TextStyle(color: Color(0xFFD7EEE1), fontSize: 13)),
      if (google) ...[
        const SizedBox(height: 12),
        const Text('Terhubung dengan Google', style: TextStyle(color: Color(0xFFD7EEE1), fontSize: 11)),
      ],
    ]),
  );

  Widget _heading(String title, String subtitle) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Text(title, style: AppTextStyles.sectionTitle.copyWith(fontSize: 16)),
    const SizedBox(height: 4),
    Text(subtitle, style: AppTextStyles.cardSubtitle.copyWith(fontSize: 12)),
  ]);

  Widget _stat(String label, int value, IconData icon, String route) => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(18),
    child: InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () => Navigator.pushNamed(context, route),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFE5ECE5))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 21, color: AppColors.primary),
          const SizedBox(height: 12),
          Text('$value', style: AppTextStyles.sectionTitle.copyWith(fontSize: 21)),
          const SizedBox(height: 3),
          Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.cardSubtitle.copyWith(fontSize: 11)),
        ]),
      ),
    ),
  );

  Widget _card({required List<Widget> children}) => Container(
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: const Color(0xFFE5ECE5))),
    child: Column(children: children),
  );

  Widget _divider() => const Padding(padding: EdgeInsets.only(left: 62, right: 16), child: Divider(height: 1, color: Color(0xFFF0F2EF)));

  Widget _info(IconData icon, String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
    child: Row(children: [
      _icon(icon), const SizedBox(width: 12),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: AppTextStyles.cardSubtitle.copyWith(fontSize: 11)),
        const SizedBox(height: 3),
        Text(value, style: AppTextStyles.cardTitle.copyWith(fontSize: 13), overflow: TextOverflow.ellipsis),
      ])),
    ]),
  );

  Widget _action(IconData icon, String title, String subtitle, VoidCallback? onTap) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 3),
    leading: _icon(icon),
    title: Text(title, style: AppTextStyles.cardTitle.copyWith(fontSize: 13)),
    subtitle: Text(subtitle, style: AppTextStyles.cardSubtitle.copyWith(fontSize: 11.5)),
    trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.iconMuted),
    onTap: onTap,
  );

  Widget _icon(IconData icon) => Container(
    width: 36, height: 36,
    decoration: BoxDecoration(color: const Color(0xFFEDF6EF), borderRadius: BorderRadius.circular(11)),
    child: Icon(icon, size: 19, color: AppColors.primary),
  );
}
