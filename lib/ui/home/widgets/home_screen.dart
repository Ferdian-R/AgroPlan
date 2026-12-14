import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:agroplan/domain/models/lahan.dart';
import 'package:agroplan/ui/auth/view_models/auth_provider.dart';
import 'package:agroplan/ui/core/theme/app_colors.dart';
import 'package:agroplan/ui/core/theme/app_text_styles.dart';
import 'package:agroplan/ui/core/widgets/app_photo_image.dart';
import 'package:agroplan/ui/core/widgets/lahan_actions_sheet.dart';
import 'package:agroplan/ui/home/widgets/home_hero_banner.dart';
import 'package:agroplan/ui/home/widgets/home_notifikasi_sheet.dart';
import 'package:agroplan/ui/lahan/view_models/lahan_provider.dart';
import 'package:agroplan/ui/lahan/view_models/siklus_provider.dart';
import 'package:agroplan/ui/lahan/widgets/daftar_lahan_screen.dart';
import 'package:agroplan/ui/lahan/widgets/daftar_siklus_screen.dart';
import 'package:agroplan/ui/lahan/widgets/detail_lahan_screen.dart';
import 'package:agroplan/ui/lahan/widgets/lahan_cache_banner.dart';
import 'package:agroplan/ui/lahan/widgets/ringkasan_umur_tanaman.dart';
import 'package:agroplan/ui/lahan/widgets/tambah_lahan_screen.dart';
import 'package:agroplan/ui/laporan/widgets/riwayat_laporan_screen.dart';
import 'package:agroplan/ui/laporan/widgets/tambah_laporan_screen.dart';
import 'package:agroplan/ui/notifikasi/widgets/pusat_notifikasi_screen.dart';
import 'package:agroplan/ui/perawatan/view_models/perawatan_provider.dart';
import 'package:agroplan/ui/perawatan/widgets/estimasi_panen_screen.dart';
import 'package:agroplan/ui/perawatan/widgets/jadwal_list_screen.dart';
import 'package:agroplan/ui/perawatan/widgets/riwayat_panen_screen.dart';
import 'package:agroplan/ui/profil/widgets/profil_screen.dart';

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

              const HomeHeroBanner(),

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
                      onPressed: () => showHomeNotifikasiSheet(context),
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
  // 2. LAYANAN & FITUR (Menu 4 Kolom x 2 Baris - Ringkas & Mudah Dibaca)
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
                      onTap: () => showLahanActionsSheet(context, lahan),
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
