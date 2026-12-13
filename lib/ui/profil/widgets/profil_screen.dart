import 'package:flutter/material.dart';
import 'package:agroplan/utils/validators.dart';
import 'package:agroplan/data/services/api_cache_service.dart';
import 'package:agroplan/data/services/offline_manager.dart';
import 'package:agroplan/data/services/photo_cache_service.dart';
import 'package:agroplan/ui/core/widgets/offline_info_dialog.dart';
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
    await _clearLocalSessionAndNavigateToLogin();
  }

  Future<void> _clearLocalSessionAndNavigateToLogin({bool callLogout = true}) async {
    final offline = context.read<OfflineManager?>();
    await offline?.activate(null);
    if (!mounted) return;
    context.read<CachedApiService?>()?.setAccount(null);
    PhotoCacheService.instance.setAccount(null);
    OfflineInfoDialog.resetOfflineNotice();
    context.read<LahanProvider>().clearData();
    context.read<SiklusProvider>().clearData();
    context.read<LaporanProvider>().clearData();
    context.read<PerawatanProvider>().clearData();
    context.read<PanenProvider>().clearData();
    if (callLogout) {
      context.read<AuthProvider>().logout();
    }
    Navigator.of(context).pushNamedAndRemoveUntil('/login', (_) => false);
  }

  Future<void> _bukaDialogEditProfil() async {
    final auth = context.read<AuthProvider>();
    final namaController = TextEditingController(text: auth.userName ?? '');
    final phoneController = TextEditingController(
      text: (auth.userPhone == null || auth.userPhone == '-') ? '' : auth.userPhone!,
    );
    final formKey = GlobalKey<FormState>();

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Ubah Profil'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: namaController,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Nama Lengkap',
                  prefixIcon: Icon(Icons.person_outline_rounded),
                ),
                validator: (val) {
                  final v = val?.trim() ?? '';
                  if (v.isEmpty) return 'Nama lengkap wajib diisi.';
                  if (v.length < 2) return 'Nama minimal 2 karakter.';
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: phoneController,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Nomor Telepon (opsional)',
                  prefixIcon: Icon(Icons.phone_outlined),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () async {
              if (!(formKey.currentState?.validate() ?? false)) return;
              final ok = await auth.updateProfile(
                nama: namaController.text,
                nomorHp: phoneController.text,
              );
              if (!dialogCtx.mounted) return;
              if (ok) {
                Navigator.pop(dialogCtx, true);
              } else {
                ScaffoldMessenger.of(dialogCtx).showSnackBar(
                  SnackBar(
                    content: Text(auth.errorMessage ?? 'Gagal memperbarui profil.'),
                    backgroundColor: AppColors.error,
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              }
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );

    namaController.dispose();
    phoneController.dispose();

    if (saved == true && mounted) {
      await showDialog<void>(
        context: context,
        builder: (_) => const OfflineInfoDialog(
          title: 'Profil Diperbarui',
          message: 'Informasi nama dan nomor telepon akun Anda telah disimpan.',
          icon: Icons.check_circle_outline_rounded,
          iconColor: AppColors.primary,
          iconBgColor: AppColors.chipGreenBg,
          buttonText: 'OK',
        ),
      );
    }
  }

  Future<void> _bukaDialogGantiPassword() async {
    final auth = context.read<AuthProvider>();
    final currentController = TextEditingController();
    final newController = TextEditingController();
    final confirmController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final changed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Ganti Kata Sandi'),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: currentController,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Kata Sandi Saat Ini',
                    prefixIcon: Icon(Icons.lock_outline_rounded),
                  ),
                  validator: (val) =>
                      (val == null || val.isEmpty) ? 'Masukkan kata sandi saat ini.' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: newController,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Kata Sandi Baru (min. 8 karakter)',
                    helperText: 'Huruf kecil, huruf besar, angka, dan simbol',
                    prefixIcon: Icon(Icons.key_outlined),
                  ),
                  validator: (val) {
                    final error = Validators.newPassword(val);
                    if (error != null) return error;
                    if (val == currentController.text) {
                      return 'Kata sandi baru harus berbeda.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: confirmController,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Ulangi Kata Sandi Baru',
                    prefixIcon: Icon(Icons.verified_outlined),
                  ),
                  validator: (val) =>
                      val != newController.text ? 'Konfirmasi kata sandi tidak cocok.' : null,
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () async {
              if (!(formKey.currentState?.validate() ?? false)) return;
              final ok = await auth.changePassword(
                currentPassword: currentController.text,
                newPassword: newController.text,
              );
              if (!dialogCtx.mounted) return;
              if (ok) {
                Navigator.pop(dialogCtx, true);
              } else {
                ScaffoldMessenger.of(dialogCtx).showSnackBar(
                  SnackBar(
                    content: Text(auth.errorMessage ?? 'Gagal mengganti kata sandi.'),
                    backgroundColor: AppColors.error,
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              }
            },
            child: const Text('Perbarui'),
          ),
        ],
      ),
    );

    currentController.dispose();
    newController.dispose();
    confirmController.dispose();

    if (changed == true && mounted) {
      await showDialog<void>(
        context: context,
        builder: (_) => const OfflineInfoDialog(
          title: 'Kata Sandi Diperbarui',
          message: 'Kata sandi akun Anda telah berhasil diperbarui.',
          icon: Icons.check_circle_outline_rounded,
          iconColor: AppColors.primary,
          iconBgColor: AppColors.chipGreenBg,
          buttonText: 'OK',
        ),
      );
    }
  }

  Future<void> _bukaDialogHapusAkun() async {
    final auth = context.read<AuthProvider>();
    final isGoogle = auth.authProviderName == 'google';
    final inputController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final deleted = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Hapus Akun Permanen?'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Seluruh data lahan, siklus tanam, jadwal perawatan, laporan kondisi, dan riwayat panen pada akun ini akan dihapus permanen dan tidak dapat dikembalikan.',
                style: TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: inputController,
                obscureText: !isGoogle,
                decoration: InputDecoration(
                  labelText: isGoogle
                      ? 'Ketik HAPUS untuk konfirmasi'
                      : 'Masukkan Kata Sandi Anda',
                  prefixIcon: Icon(
                    isGoogle ? Icons.warning_amber_rounded : Icons.lock_outline_rounded,
                  ),
                ),
                validator: (val) {
                  final v = val ?? '';
                  if (isGoogle) {
                    return v.trim().toUpperCase() == 'HAPUS'
                        ? null
                        : 'Ketik kata HAPUS dengan benar.';
                  }
                  return v.isEmpty ? 'Kata sandi wajib diisi.' : null;
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () async {
              if (!(formKey.currentState?.validate() ?? false)) return;
              final ok = await auth.deleteAccount(
                password: isGoogle ? null : inputController.text,
                confirm: isGoogle ? inputController.text.trim() : null,
              );
              if (!dialogCtx.mounted) return;
              if (ok) {
                Navigator.pop(dialogCtx, true);
              } else {
                ScaffoldMessenger.of(dialogCtx).showSnackBar(
                  SnackBar(
                    content: Text(auth.errorMessage ?? 'Gagal menghapus akun.'),
                    backgroundColor: AppColors.error,
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              }
            },
            child: const Text('Hapus Permanen'),
          ),
        ],
      ),
    );

    inputController.dispose();

    if (deleted == true && mounted) {
      await _clearLocalSessionAndNavigateToLogin(callLogout: false);
    }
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
            _heading('Pengaturan akun', 'Kelola profil, keamanan, dan data akun'),
            const SizedBox(height: 12),
            _card(children: [
              _action(
                Icons.edit_outlined,
                'Ubah profil',
                'Perbarui nama lengkap dan nomor telepon',
                _bukaDialogEditProfil,
              ),
              _divider(),
              _action(
                Icons.lock_reset_rounded,
                'Ganti kata sandi',
                'Perbarui kata sandi masuk akun Anda',
                _bukaDialogGantiPassword,
              ),
              _divider(),
              _action(
                Icons.person_remove_outlined,
                'Hapus akun',
                'Hapus akun beserta seluruh data pertanian secara permanen',
                _bukaDialogHapusAkun,
              ),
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
              Consumer<OfflineManager?>(
                builder: (context, offline, _) {
                  final pending = offline?.pendingCount ?? 0;
                  return OutlinedButton.icon(
                    onPressed: () => showDialog<void>(
                      context: context,
                      builder: (_) => const OfflineQueueDialog(),
                    ),
                    icon: const Icon(Icons.sync),
                    label: Text(
                      pending > 0
                          ? 'Perubahan di HP ($pending menunggu)'
                          : 'Perubahan di HP',
                    ),
                  );
                },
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

  Widget _action(IconData icon, String title, String subtitle, VoidCallback? onTap) => Material(color: Colors.transparent, child: ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 3),
    leading: _icon(icon),
    title: Text(title, style: AppTextStyles.cardTitle.copyWith(fontSize: 13)),
    subtitle: Text(subtitle, style: AppTextStyles.cardSubtitle.copyWith(fontSize: 11.5)),
    trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.iconMuted),
    onTap: onTap,
  ));

  Widget _icon(IconData icon) => Container(
    width: 36, height: 36,
    decoration: BoxDecoration(color: const Color(0xFFEDF6EF), borderRadius: BorderRadius.circular(11)),
    child: Icon(icon, size: 19, color: AppColors.primary),
  );
}
