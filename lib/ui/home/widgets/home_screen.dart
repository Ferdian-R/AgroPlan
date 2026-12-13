import 'package:flutter/material.dart';
import 'package:agroplan/ui/core/widgets/app_photo_image.dart';
import 'package:agroplan/ui/lahan/widgets/lahan_cache_banner.dart';
import 'package:provider/provider.dart';
import 'package:agroplan/data/services/fcm_service.dart';
import 'package:agroplan/domain/models/lahan.dart';
import 'package:agroplan/domain/models/push_notification_message.dart';
import 'package:agroplan/ui/auth/view_models/auth_provider.dart';
import 'package:agroplan/ui/lahan/view_models/lahan_provider.dart';
import 'package:agroplan/ui/perawatan/view_models/perawatan_provider.dart';
import 'package:agroplan/ui/lahan/view_models/siklus_provider.dart';
import 'package:agroplan/ui/core/theme/app_colors.dart';
import 'package:agroplan/ui/core/theme/app_spacing.dart';
import 'package:agroplan/ui/core/theme/app_text_styles.dart';
import 'package:agroplan/ui/notifikasi/widgets/pusat_notifikasi_screen.dart';
import 'package:agroplan/ui/profil/widgets/profil_screen.dart';
import 'package:agroplan/ui/perawatan/widgets/estimasi_panen_screen.dart';
import 'package:agroplan/ui/perawatan/widgets/jadwal_list_screen.dart';
import 'package:agroplan/ui/perawatan/widgets/riwayat_panen_screen.dart';
import 'package:agroplan/ui/lahan/widgets/tambah_lahan_screen.dart';
import 'package:agroplan/ui/lahan/widgets/daftar_lahan_screen.dart';
import 'package:agroplan/ui/lahan/widgets/detail_lahan_screen.dart';
import 'package:agroplan/ui/lahan/widgets/daftar_siklus_screen.dart';
import 'package:agroplan/ui/laporan/widgets/riwayat_laporan_screen.dart';
import 'package:agroplan/ui/laporan/widgets/tambah_laporan_screen.dart';
import 'package:agroplan/ui/lahan/widgets/ringkasan_umur_tanaman.dart';

/// Layar Beranda (Home Screen) AgroPlan:
/// 1. Top Header: Sapaan petani aktif, tombol Notifikasi & Profil.
/// 2. Hero Banner: "Bertani Lebih Terencana" dengan tombol aksi cepat.
/// 3. Layanan & Fitur: Grid 8 menu inti sesuai PRD.
/// 4. Lahan Pertanian: Daftar kartu lahan horizontal dengan foto & aksi cepat.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  /// Membuka Pusat Notifikasi & Uji Notifikasi Status Bar / Control Panel HP
  void _bukaPusatNotifikasi(BuildContext context) {
    final siklusAktif = context
        .read<SiklusProvider>()
        .siklusList
        .where((s) => s.isBerjalan && (s.isJadwalTanamHariIni || s.isRencanaTanamMendatang))
        .toList()
      ..sort((a, b) => a.tanggalRencanaTanam.compareTo(b.tanggalRencanaTanam));

    showModalBottomSheet(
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
                    decoration: BoxDecoration(
                      color: AppColors.chipGreenBg,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.notifications_active_rounded, color: AppColors.primary, size: 24),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Pusat Notifikasi HP',
                          style: AppTextStyles.sectionTitle.copyWith(fontSize: 17),
                        ),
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
                          color: s.isJadwalTanamHariIni
                              ? Colors.orange.shade800
                              : AppColors.primary,
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${s.komoditas} • ${s.namaLahan}',
                                style: AppTextStyles.cardTitle.copyWith(fontSize: 13),
                              ),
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
                label: const Text(
                  'Lihat Semua Pengingat Tanam & Perawatan',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                onPressed: () {
                  Navigator.pop(ctx);
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const PusatNotifikasiScreen()),
                  );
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
                    title: first != null
                        ? 'Pengingat Rencana Tanam: ${first.komoditas}'
                        : 'Pengingat Tanam AgroPlan',
                    body: first != null
                        ? 'Rencana tanam ${first.komoditas} di ${first.namaLahan} (${first.formattedTanggalTanam}).'
                        : 'Ini adalah pengingat percobaan dari AgroPlan.',
                  );
                  if (ctx.mounted) {
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(res.message),
                        backgroundColor:
                            res.success ? AppColors.primary : AppColors.error,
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
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const JadwalListScreen()),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Dialog opsi manajemen lahan (edit/hapus)
  void _showLandOptions(BuildContext context, Lahan lahan) {
    showModalBottomSheet(
      context: context,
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
                onTap: () async {
                  Navigator.pop(ctx);
                  final confirmed = await showDialog<bool>(
                    context: context,
                    builder: (dialogContext) => AlertDialog(
                      title: const Text('Hapus Lahan?'),
                      content: Text('Hapus "${lahan.namaLahan}" beserta siklus dan data terkait?'),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Batal')),
                        FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Hapus')),
                      ],
                    ),
                  );
                  if (confirmed != true || !context.mounted) return;
                  await context.read<SiklusProvider>().batalkanPengingatUntukLahan(lahan.idLahan);
                  if (!context.mounted) return;
                  final success =
                      await context.read<LahanProvider>().hapusLahan(lahan.idLahan);
                  if (context.mounted && success) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Lahan "${lahan.namaLahan}" berhasil dihapus'),
                        backgroundColor: AppColors.textPrimary,
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  } else if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                      content: Text(context.read<LahanProvider>().errorMessage ?? 'Lahan belum dapat dihapus. Coba lagi.'),
                      backgroundColor: AppColors.error,
                      behavior: SnackBarBehavior.floating,
                    ));
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lahanProvider = context.watch<LahanProvider>();
    final daftarLahan = lahanProvider.lahanList;

    return Scaffold(
      backgroundColor: AppColors.homeBackground,
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ═════════════════════════════════════════════════
              // 1. TOP HEADER (LOKASI, NOTIFIKASI, PROFIL)
              // ═════════════════════════════════════════════════
              _buildTopHeader(context),

              const SizedBox(height: 16),

              // ═════════════════════════════════════════════════
              // 2. HERO BANNER ("BERTANI LEBIH TERENCANA")
              // ═════════════════════════════════════════════════
              _buildHeroBanner(context),

              const SizedBox(height: 16),
              _buildUmurTanaman(context),
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Material(
                  color: AppColors.chipGreenBg,
                  borderRadius: BorderRadius.circular(16),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => Navigator.push(context, MaterialPageRoute(
                      builder: (_) => const TambahLaporanScreen(),
                    )),
                    child: const Padding(
                      padding: EdgeInsets.all(16),
                      child: Row(children: [
                        Icon(Icons.edit_note_rounded, color: AppColors.primary, size: 30),
                        SizedBox(width: 12),
                        Expanded(child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Catat kondisi hari ini', style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.primary)),
                            SizedBox(height: 3),
                            Text('Buat laporan kondisi tanaman', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                          ],
                        )),
                        Icon(Icons.chevron_right, color: AppColors.primary),
                      ]),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 22),

              // ═════════════════════════════════════════════════
              // 3. LAYANAN & FITUR (MENU 4 KOLOM X 2 BARIS)
              // ═════════════════════════════════════════════════
              _buildPopularServices(context),

              const SizedBox(height: 24),

              // ═════════════════════════════════════════════════
              // 4. DAFTAR LAHAN (DI BAWAH MENU)
              // ═════════════════════════════════════════════════
              _buildLahanSection(context, daftarLahan),

              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildUmurTanaman(BuildContext context) {
    final provider = context.watch<SiklusProvider>();
    final aktif = provider.siklusList.where((s) => s.isBerjalan).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(children: [
            Expanded(child: Text('Tanaman Saya', style: AppTextStyles.sectionTitle.copyWith(fontSize: 16))),
            TextButton.icon(
              onPressed: () => tampilkanPenjelasanHst(context),
              icon: const Icon(Icons.info_outline, size: 18),
              label: const Text('Apa itu HST?'),
            ),
          ]),
        ),
        if (aktif.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: provider.isLoading
                ? const Text('Memuat tanaman…')
                : provider.errorMessage != null
                    ? const Text('Data tanaman belum dapat dimuat.')
                    : TextButton.icon(
                        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const DaftarSiklusScreen())),
                        icon: const Icon(Icons.add_circle_outline),
                        label: const Text('Belum ada siklus aktif. Mulai siklus tanam'),
                      ),
          )
        else
          SizedBox(
            height: 210,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              itemCount: aktif.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (context, index) {
                final siklus = aktif[index];
                return SizedBox(
                  width: 270,
                  child: RingkasanUmurTanaman(
                    siklus: siklus,
                    onJadwal: () => Navigator.push(context, MaterialPageRoute(
                      builder: (_) => JadwalListScreen(initialSiklusId: siklus.idSiklus),
                    )),
                    onLapor: () => Navigator.push(context, MaterialPageRoute(
                      builder: (_) => TambahLaporanScreen(initialLahanId: siklus.idLahan, initialSiklusId: siklus.idSiklus),
                    )),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }

  // ─────────────────────────────────────────────────────────────
  // 1. TOP HEADER (Sapaan Petani Aktif, Notifikasi, Profil)
  // ─────────────────────────────────────────────────────────────
  Widget _buildTopHeader(BuildContext context) {
    final namaPetani = context.watch<AuthProvider>().userName;
    final sapaan = (namaPetani != null && namaPetani.trim().isNotEmpty)
        ? 'Halo, ${namaPetani.trim()}'
        : 'Halo, Petani AgroPlan';

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(20)),
        boxShadow: [
          BoxShadow(
            color: Color(0x08000000),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.chipGreenBg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.eco_rounded,
              color: AppColors.primary,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  sapaan,
                  style: AppTextStyles.cardTitle.copyWith(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  'Kelola lahan, siklus tanam & panen Anda',
                  style: AppTextStyles.cardSubtitle.copyWith(
                    fontSize: 11.5,
                    color: AppColors.textSecondary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          // Notifikasi dengan titik merah jika ada pengingat tanam atau perawatan aktif
          Builder(
            builder: (context) {
              final siklusList = context.watch<SiklusProvider>().siklusList;
              final hasPengingatTanam = siklusList.any(
                (s) => s.isBerjalan && (s.isJadwalTanamHariIni || s.isRencanaTanamMendatang),
              );
              final hasPerawatanJatuhTempo =
                  context.watch<PerawatanProvider>().jadwalJatuhTempo.isNotEmpty;
              final showBadge = hasPengingatTanam || hasPerawatanJatuhTempo;

              return Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AppColors.homeBackground,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.divider.withValues(alpha: 0.6)),
                    ),
                    child: IconButton(
                      icon: const Icon(
                        Icons.notifications_none_rounded,
                        color: AppColors.textPrimary,
                        size: 20,
                      ),
                      onPressed: () {
                        _bukaPusatNotifikasi(context);
                      },
                    ),
                  ),
                  if (showBadge)
                    Positioned(
                      top: 8,
                      right: 8,
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: AppColors.badgeRed,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(width: 8),
          // Avatar Profil
          GestureDetector(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const ProfilScreen(),
                ),
              );
            },
            child: Container(
              width: 40,
              height: 40,
              decoration: const BoxDecoration(
                color: AppColors.primary,
                shape: BoxShape.circle,
              ),
              child: const Center(
                child: Icon(
                  Icons.person_rounded,
                  color: Colors.white,
                  size: 22,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────
  // 2. HERO BANNER (Gambar 1 Bersih + Teks, Tombol, Gradasi Manual)
  // ─────────────────────────────────────────────────────────────
  Widget _buildHeroBanner(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        height: 178,
        width: double.infinity,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: AppColors.primary.withValues(alpha: 0.16),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Gambar Ilustrasi Bersih (Gambar 1)
              Image.asset(
                'assets/images/banner_petani_clean.png',
                fit: BoxFit.cover,
                alignment: Alignment.centerRight,
              ),

              // Gradasi Hijau Gelap Manual di Kiri
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      stops: const [0.0, 0.44, 0.66, 0.90],
                      colors: [
                        const Color(0xFF14452F).withValues(alpha: 0.97),
                        const Color(0xFF14452F).withValues(alpha: 0.88),
                        const Color(0xFF14452F).withValues(alpha: 0.48),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),

              // Konten Manual: Teks, Ceklis, dan Tombol Interaktif
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                child: SizedBox(
                  width: MediaQuery.of(context).size.width * 0.62,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // Subtitle & Judul Utama
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Kelola lahan dengan lebih mudah',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.92),
                              fontSize: 11,
                              fontWeight: FontWeight.w400,
                              letterSpacing: 0.2,
                            ),
                          ),
                          const SizedBox(height: 3),
                          const Text(
                            'Bertani Lebih\nTerencana.',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              height: 1.15,
                              letterSpacing: -0.3,
                            ),
                          ),
                        ],
                      ),

                      // Poin Ceklis
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _buildBannerCheckItem('Catat lahan dan siklus tanam'),
                          const SizedBox(height: 3),
                          _buildBannerCheckItem('Pantau kondisi dan pengingat'),
                        ],
                      ),

                      // Tombol Aksi Manual
                      FittedBox(
                        alignment: Alignment.centerLeft,
                        child: Row(
                          children: [
                            // Tombol 1: Tambah Lahan (Tombol Putih)
                            Material(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(20),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(20),
                                onTap: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => const TambahLahanScreen(),
                                    ),
                                  );
                                },
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 11,
                                    vertical: 6,
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: const [
                                      Icon(
                                        Icons.spa_rounded,
                                        size: 13,
                                        color: AppColors.primary,
                                      ),
                                      SizedBox(width: 4),
                                      Text(
                                        'Tambah Lahan',
                                        style: TextStyle(
                                          color: AppColors.primary,
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),

                            const SizedBox(width: 7),

                            // Tombol 2: Lihat Jadwal (Tombol Kaca / Outlined)
                            Material(
                              color: Colors.white.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(20),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(20),
                                onTap: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => const JadwalListScreen(),
                                    ),
                                  );
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 11,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                      color: Colors.white.withValues(alpha: 0.85),
                                      width: 1.1,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: const [
                                      Icon(
                                        Icons.calendar_month_outlined,
                                        size: 13,
                                        color: Colors.white,
                                      ),
                                      SizedBox(width: 4),
                                      Text(
                                        'Lihat Jadwal',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBannerCheckItem(String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 13,
          height: 13,
          decoration: const BoxDecoration(
            color: Color(0xFF68D391),
            shape: BoxShape.circle,
          ),
          child: const Center(
            child: Icon(
              Icons.check_rounded,
              size: 9,
              color: Color(0xFF14452F),
            ),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          text,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.95),
            fontSize: 10.5,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  // ─────────────────────────────────────────────────────────────
  // 3. LAYANAN & FITUR (Menu 4 Kolom x 2 Baris - Ringkas & Mudah Dibaca)
  // ─────────────────────────────────────────────────────────────
  Widget _buildPopularServices(BuildContext context) {
    final menuRow1 = [
      ('Siklus Tanam', Icons.spa_outlined, const DaftarSiklusScreen()),
      ('Laporan', Icons.assignment_outlined, const RiwayatLaporanScreen()),
      ('Jadwal', Icons.calendar_month_outlined, const JadwalListScreen()),
      ('Estimasi', Icons.trending_up_rounded, const EstimasiPanenScreen()),
    ];
    final menuRow2 = [
      ('Riwayat Panen', Icons.inventory_2_outlined, const RiwayatPanenScreen()),
      ('Tambah Lahan', Icons.add_location_alt_outlined, const TambahLahanScreen()),
      ('Notifikasi', Icons.notifications_active_outlined, const PusatNotifikasiScreen()),
      ('Daftar Lahan', Icons.grid_view_rounded, const DaftarLahanScreen()),
    ];

    Widget buildRow(List<(String, IconData, Widget)> items) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: items
            .map(
              (item) => Expanded(
                child: _buildServiceItem(
                  title: item.$1,
                  icon: item.$2,
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => item.$3),
                  ),
                ),
              ),
            )
            .toList(),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Layanan & Fitur',
            style: AppTextStyles.cardTitle.copyWith(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 14),
          buildRow(menuRow1),
          const SizedBox(height: 16),
          buildRow(menuRow2),
        ],
      ),
    );
  }

  Widget _buildServiceItem({
    required String title,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                color: const Color(0xFFF1F8F4),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: AppColors.primary.withValues(alpha: 0.12),
                  width: 1,
                ),
              ),
              child: Center(
                child: Icon(
                  icon,
                  color: AppColors.primary,
                  size: 25,
                ),
              ),
            ),
            const SizedBox(height: 7),
            SizedBox(
              height: 30,
              child: Center(
                child: Text(
                  title,
                  textAlign: TextAlign.center,
                  style: AppTextStyles.cardTitle.copyWith(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textPrimary,
                    height: 1.2,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────
  // 4. DAFTAR LAHAN (Di bawah Menu - Modern Card Layout)
  // ─────────────────────────────────────────────────────────────
  Widget _buildLahanSection(BuildContext context, List<Lahan> daftarLahan) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Section Header
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Lahan Pertanian Anda',
                style: AppTextStyles.cardTitle.copyWith(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              InkWell(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const DaftarLahanScreen(),
                    ),
                  );
                },
                borderRadius: BorderRadius.circular(6),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  child: Row(
                    children: [
                      Text(
                        'Lihat semua',
                        style: AppTextStyles.cardSubtitle.copyWith(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(width: 2),
                      const Icon(
                        Icons.arrow_forward_ios_rounded,
                        size: 11,
                        color: AppColors.primary,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 12),

        const LahanCacheBanner(),
        if (daftarLahan.isEmpty && context.watch<LahanProvider>().isLoading)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (daftarLahan.isEmpty && context.watch<LahanProvider>().errorMessage != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Card(child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(children: [
                const Icon(Icons.cloud_off_outlined, color: AppColors.iconMuted),
                const SizedBox(height: 8),
                const Text('Data lahan belum dapat dimuat. Periksa koneksi Anda.', textAlign: TextAlign.center),
                TextButton(onPressed: () => context.read<LahanProvider>().loadDaftarLahan(), child: const Text('Coba lagi')),
              ]),
            )),
          )
        else if (daftarLahan.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.divider),
              ),
              child: Center(
                child: Column(
                  children: [
                    const Icon(Icons.yard_outlined, size: 40, color: AppColors.iconMuted),
                    const SizedBox(height: 8),
                    Text(
                      'Belum ada data lahan',
                      style: AppTextStyles.cardTitle,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Tekan tombol di bawah untuk menambahkan lahan baru Anda.',
                      style: AppTextStyles.cardSubtitle,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const TambahLahanScreen(),
                          ),
                        );
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary,
                      ),
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Tambah Lahan Sekarang'),
                    ),
                  ],
                ),
              ),
            ),
          )
        else
          // Horizontal listview of modern cards seperti Gambar 1 ("Recommended for you")
          SizedBox(
            height: 245,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              itemCount: daftarLahan.length + 1, // +1 untuk kartu Tambah Lahan di akhir
              separatorBuilder: (_, _) => const SizedBox(width: 14),
              itemBuilder: (context, index) {
                if (index == daftarLahan.length) {
                  // Kartu "+ Tambah Lahan Baru" di akhir scroll
                  return _buildAddLahanCard(context);
                }
                return _buildModernLandCard(context, daftarLahan[index]);
              },
            ),
          ),
      ],
    );
  }

  /// Kartu Lahan Modern dengan foto, badge, status, dan tombol aksi
  Widget _buildModernLandCard(BuildContext context, Lahan lahan) {
    final String imageAsset = (lahan.fotoUrl != null && lahan.fotoUrl!.isNotEmpty)
        ? lahan.fotoUrl!
        : '';

    return Container(
      width: 220,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.divider.withValues(alpha: 0.7)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A000000),
            blurRadius: 8,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => DetailLahanScreen(lahan: lahan),
              ),
            );
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Foto Lahan dengan Badge Komoditas & Tombol Titik Tiga
              Stack(
                children: [
                  ClipRRect(
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
                    child: SizedBox(
                      height: 110,
                      width: double.infinity,
                      child: _buildCardImage(imageAsset),
                    ),
                  ),

                  // Badge Komoditas & Luas
                  Positioned(
                    top: 8,
                    left: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.92),
                        borderRadius: BorderRadius.circular(8),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x14000000),
                            blurRadius: 4,
                          ),
                        ],
                      ),
                      child: Text(
                        lahan.chipText,
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.bold,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ),

                  // Menu Titik Tiga
                  Positioned(
                    top: 8,
                    right: 8,
                    child: InkWell(
                      onTap: () => _showLandOptions(context, lahan),
                      borderRadius: BorderRadius.circular(15),
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.4),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.more_vert,
                          size: 16,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),

              // Detail Info Lahan
              Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      lahan.namaLahan,
                      style: AppTextStyles.cardTitle.copyWith(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        const Icon(
                          Icons.location_on_outlined,
                          size: 13,
                          color: AppColors.textSecondary,
                        ),
                        const SizedBox(width: 3),
                        Expanded(
                          child: Text(
                            lahan.lokasi ?? 'Lokasi Lahan',
                            style: AppTextStyles.cardSubtitle.copyWith(fontSize: 11),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),

                    // Tombol Aksi "Lihat Jadwal"
                    SizedBox(
                      width: double.infinity,
                      height: 32,
                      child: OutlinedButton(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const JadwalListScreen(),
                            ),
                          );
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.primary,
                          side: const BorderSide(color: AppColors.primary, width: 1.2),
                          padding: EdgeInsets.zero,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        child: const Text(
                          'Lihat Jadwal',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Kartu Tambah Lahan Cepat di Akhir Scroll
  Widget _buildAddLahanCard(BuildContext context) {
    return Container(
      width: 140,
      decoration: BoxDecoration(
        color: const Color(0xFFF1F8F4),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppColors.primary.withValues(alpha: 0.25),
          style: BorderStyle.solid,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const TambahLahanScreen(),
              ),
            );
          },
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: const BoxDecoration(
                  color: AppColors.primary,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.add,
                  color: Colors.white,
                  size: 24,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Tambah\nLahan Baru',
                textAlign: TextAlign.center,
                style: AppTextStyles.cardTitle.copyWith(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }



  Widget _buildCardImage(String path) => AppPhotoImage(
        path: path,
        fallback: Container(
          color: AppColors.chipGreenBg,
          child: Icon(
            path.isEmpty ? Icons.image_outlined : Icons.yard,
            color: AppColors.primary,
            size: 36,
          ),
        ),
      );


}
