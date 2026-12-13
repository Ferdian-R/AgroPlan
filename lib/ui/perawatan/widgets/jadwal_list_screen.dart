import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:agroplan/domain/models/jadwal_perawatan.dart';
import 'package:agroplan/domain/models/siklus_tanam.dart';
import 'package:agroplan/ui/lahan/view_models/lahan_provider.dart';
import 'package:agroplan/ui/perawatan/view_models/perawatan_provider.dart';
import 'package:agroplan/ui/lahan/view_models/siklus_provider.dart';
import 'package:agroplan/ui/core/theme/app_colors.dart';
import 'package:agroplan/ui/core/theme/app_spacing.dart';
import 'package:agroplan/ui/core/theme/app_text_styles.dart';
import 'package:agroplan/ui/core/widgets/jadwal_success_dialog.dart';
import 'package:agroplan/ui/core/widgets/offline_info_dialog.dart';
import 'package:agroplan/ui/perawatan/widgets/tambah_jadwal_screen.dart';
import 'package:agroplan/ui/perawatan/widgets/estimasi_panen_screen.dart';
import 'package:agroplan/ui/lahan/widgets/ringkasan_umur_tanaman.dart';

/// Layar Daftar Jadwal Perawatan (Modul 3: FR-13, FR-14, FR-15).
///
/// Workflow Lengkap:
/// - Create: Tap FAB "+" → Form → Dialog Sukses → Muncul di List.
/// - Read: Empty state jika belum ada, List Card jika sudah ada.
/// - Update Status: Tap tombol status → Pilih Belum/Selesai/Ditunda (FR-15).
/// - Update Data: Tap kartu / icon edit → Form edit → Simpan.
/// - Delete: Tap icon hapus → Konfirmasi dialog → Terhapus.
/// - Estimasi Panen: Navigasi ke layar estimasi panen (FR-16).
class JadwalListScreen extends StatefulWidget {
  final int? highlightedJadwalId;
  final int? initialSiklusId;

  const JadwalListScreen({
    super.key,
    this.highlightedJadwalId,
    this.initialSiklusId,
  });

  @override
  State<JadwalListScreen> createState() => _JadwalListScreenState();
}

class _JadwalListScreenState extends State<JadwalListScreen> {
  // Filter status & siklus aktif (FR-14)
  String _filterStatus = 'Semua'; // 'Semua', 'Belum', 'Selesai', 'Ditunda'
  int? _selectedSiklusId;

  @override
  void initState() {
    super.initState();
    _selectedSiklusId = widget.initialSiklusId;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await context.read<PerawatanProvider>().loadJadwalDariApi();
    });
  }

  /// FR-19: Kirim push notification pengingat jadwal melalui backend FCM
  Future<void> _kirimNotifikasiPengingat() async {
    final res = await context.read<PerawatanProvider>().kirimPengingatManual();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(res.message),
        backgroundColor: res.success ? AppColors.primary : AppColors.error,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  /// INPUT/EVENT: User tap FAB "+" untuk tambah jadwal baru
  Future<void> _bukaTambahJadwal() async {
    final lahanProvider = context.read<LahanProvider>();
    if (lahanProvider.lahanList.isEmpty) {
      await lahanProvider.loadDaftarLahan();
    }
    if (!mounted) return;
    final daftarLahan = lahanProvider.lahanList;

    final result = await Navigator.push<JadwalPerawatan>(
      context,
      MaterialPageRoute(
        builder: (_) => TambahJadwalScreen(daftarLahan: daftarLahan),
      ),
    );

    if (!mounted || result == null) return;

    final siklus = context.read<SiklusProvider>().getDaftarSiklusAktif(result.idLahan);
    if (siklus.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Tidak ada siklus aktif pada lahan ini.')));
      return;
    }
    final idSiklus = siklus.length == 1 ? siklus.first.idSiklus : await showDialog<int>(
      context: context, builder: (ctx) => SimpleDialog(
        title: const Text('Pilih siklus tanam'),
        children: siklus.map((s) => SimpleDialogOption(
          onPressed: () => Navigator.pop(ctx, s.idSiklus),
          child: Text('${s.komoditas} • ${s.formattedTanggalTanam}'),
        )).toList(),
      ));
    if (!mounted || idSiklus == null) return;
    try { await context.read<PerawatanProvider>().simpanJadwalServer(result, idSiklus: idSiklus); }
    catch (_) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Gagal menyimpan jadwal.'))); return; }

    if (!mounted) return;
    await JadwalSuccessDialog.show(
      context,
      title: 'Jadwal perawatan\nberhasil ditambahkan!',
      subtitle:
          'Jadwal perawatan tanaman telah disimpan dan akan muncul pada daftar jadwal Anda.',
    );
  }

  /// INPUT/EVENT: User tap icon edit / kartu jadwal untuk update
  Future<void> _bukaEditJadwal(JadwalPerawatan jadwal) async {
    final lahanProvider = context.read<LahanProvider>();
    if (lahanProvider.lahanList.isEmpty) {
      await lahanProvider.loadDaftarLahan();
    }
    if (!mounted) return;
    final daftarLahan = lahanProvider.lahanList;

    final result = await Navigator.push<JadwalPerawatan>(
      context,
      MaterialPageRoute(
        builder: (_) => TambahJadwalScreen(
          daftarLahan: daftarLahan,
          jadwalToEdit: jadwal,
        ),
      ),
    );

    if (!mounted || result == null) return;

    try { await context.read<PerawatanProvider>().simpanJadwalServer(result, edit: true); }
    catch (_) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Gagal memperbarui jadwal.'))); return; }

    if (!mounted) return;
    await JadwalSuccessDialog.show(
      context,
      title: 'Jadwal perawatan\nberhasil diperbarui!',
      subtitle:
          'Perubahan jadwal perawatan tanaman telah disimpan dan diperbarui pada daftar jadwal Anda.',
    );
  }

  /// INPUT/EVENT: User tap icon hapus untuk delete
  Future<void> _konfirmasiHapus(JadwalPerawatan jadwal) async {
    final konfirmasi = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
        ),
        backgroundColor: Colors.white,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.error.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.delete_outline,
                  color: AppColors.error, size: 22),
            ),
            const SizedBox(width: 10),
            const Text('Hapus Jadwal?'),
          ],
        ),
        content: Text(
          'Apakah Anda yakin ingin menghapus jadwal "${jadwal.namaKegiatan}"?',
          style: AppTextStyles.cardSubtitle.copyWith(fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.error,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (konfirmasi == true) {
      if (!mounted) return;
      try { await context.read<PerawatanProvider>().hapusJadwalServer(jadwal.id); }
      catch (_) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Gagal menghapus jadwal.'))); return; }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.check_circle_outline,
                  color: Colors.white, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                    'Jadwal "${jadwal.namaKegiatan}" berhasil dihapus'),
              ),
            ],
          ),
          backgroundColor: AppColors.textPrimary,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
          ),
        ),
      );
    }
  }

  /// FR-15: Tampilkan bottom sheet untuk update status pelaksanaan
  Future<void> _ubahStatusPelaksanaan(JadwalPerawatan jadwal) async {
    final provider = context.read<PerawatanProvider>();

    await showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Handle bar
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

                Text(
                  'Perbarui Status Pelaksanaan',
                  style: AppTextStyles.sectionTitle.copyWith(fontSize: 16),
                ),
                const SizedBox(height: 4),
                Text(
                  jadwal.namaKegiatan,
                  style: AppTextStyles.cardSubtitle.copyWith(fontSize: 13),
                ),
                const SizedBox(height: 16),

                // Status: Belum
                _buildStatusOption(
                  icon: Icons.schedule_outlined,
                  label: 'Belum',
                  subtitle: 'Kegiatan belum dilaksanakan',
                  color: const Color(0xFF757575),
                  isSelected: jadwal.status == StatusPelaksanaan.belum,
                  onTap: () async {
                    Navigator.pop(ctx);
                    try { await provider.ubahStatusServer(jadwal.id, 'Belum'); _showStatusSnackBar('Belum'); }
                    catch (_) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Gagal memperbarui status.'))); }
                  },
                ),
                const SizedBox(height: 8),

                // Status: Selesai
                _buildStatusOption(
                  icon: Icons.check_circle_outline,
                  label: 'Selesai',
                  subtitle: 'Kegiatan sudah dilakukan',
                  color: const Color(0xFF2E7D32),
                  isSelected: jadwal.status == StatusPelaksanaan.selesai,
                  onTap: () async {
                    Navigator.pop(ctx);
                    try { await provider.ubahStatusServer(jadwal.id, 'Selesai'); _showStatusSnackBar('Selesai'); }
                    catch (_) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Gagal memperbarui status.'))); }
                  },
                ),
                const SizedBox(height: 8),

                // Status: Ditunda
                _buildStatusOption(
                  icon: Icons.update_outlined,
                  label: 'Ditunda',
                  subtitle: 'Tunda ke tanggal baru',
                  color: const Color(0xFFE65100),
                  isSelected: jadwal.status == StatusPelaksanaan.ditunda,
                  onTap: () async {
                    Navigator.pop(ctx);
                    // Pilih tanggal tunda baru
                    await _pilihTanggalTunda(jadwal);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Pilih tanggal tunda baru (bagian dari FR-15: Ditunda)
  Future<void> _pilihTanggalTunda(JadwalPerawatan jadwal) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: now.add(const Duration(days: 1)),
      firstDate: now,
      lastDate: DateTime(now.year + 2),
      helpText: 'Pilih Tanggal Tunda Baru',
      cancelText: 'Batal',
      confirmText: 'Tunda',
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: Theme.of(context).colorScheme.copyWith(
                  primary: AppColors.primary,
                ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null && mounted) {
      try { await context.read<PerawatanProvider>().ubahStatusServer(jadwal.id, 'Ditunda', tanggal: picked); _showStatusSnackBar('Ditunda'); }
      catch (_) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Gagal memperbarui status.'))); }
    }
  }

  void _showStatusSnackBar(String status) {
    if (!mounted) return;
    final provider = context.read<PerawatanProvider>();
    if (provider.lastSavedOffline) {
      OfflineInfoDialog.showSavedOffline(
        context,
        title: 'Status Berhasil Diinputkan',
        message:
            'Status perawatan "$status" berhasil disimpan di perangkat, namun belum terkirim ke server karena Anda sedang offline. Perubahan akan otomatis dikirim saat koneksi internet kembali.',
      );
      return;
    }
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Status diperbarui menjadi "$status"'),
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.primaryNav,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
        ),
      ),
    );
  }

  Widget _buildStatusOption({
    required IconData icon,
    required String label,
    required String subtitle,
    required Color color,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return Material(
      color: isSelected ? color.withValues(alpha: 0.08) : Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected ? color : AppColors.divider,
              width: isSelected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(icon, color: color, size: 24),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: AppTextStyles.cardTitle.copyWith(
                        fontSize: 14,
                        color: color,
                      ),
                    ),
                    Text(
                      subtitle,
                      style:
                          AppTextStyles.cardSubtitle.copyWith(fontSize: 11.5),
                    ),
                  ],
                ),
              ),
              if (isSelected)
                Icon(Icons.check_circle, color: color, size: 22),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.homeBackground,
      appBar: AppBar(
        title: Text(
          'Jadwal Perawatan',
          style: AppTextStyles.sectionTitle.copyWith(fontSize: 18),
        ),
        backgroundColor: Colors.white,
        foregroundColor: AppColors.textPrimary,
        elevation: 0.5,
        actions: [
          IconButton(
            icon: const Icon(Icons.info_outline, color: AppColors.primary),
            tooltip: 'Dasar jadwal perawatan',
            onPressed: () => tampilkanPenjelasanHst(context),
          ),
          // FR-19: Tombol kirim notifikasi pengingat ke status bar / control panel HP
          IconButton(
            icon: const Icon(Icons.notifications_active_outlined,
                color: AppColors.primary, size: 24),
            tooltip: 'Kirim pengingat percobaan',
            onPressed: _kirimNotifikasiPengingat,
          ),
          // Tombol navigasi ke Estimasi Panen (FR-16)
          IconButton(
            icon: const Icon(Icons.bar_chart_rounded,
                color: AppColors.primary, size: 24),
            tooltip: 'Estimasi Panen',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const EstimasiPanenScreen(),
                ),
              );
            },
          ),
        ],
      ),
      body: Consumer<PerawatanProvider>(
        builder: (context, provider, _) {
          if (provider.isLoading) {
            return const Center(child: CircularProgressIndicator());
          }
          if (provider.errorMessage != null) {
            return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(provider.errorMessage!),
            TextButton(onPressed: provider.loadJadwalDariApi, child: const Text('Coba lagi')),
          ]));
          }
          if (provider.jadwalList.isEmpty) {
            return _buildEmptyView();
          }
          return _buildContentView(provider);
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab_jadwal',
        onPressed: _bukaTambahJadwal,
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Tambah Jadwal'),
      ),
    );
  }

  /// Konten utama: ringkasan status + filter siklus (FR-14) + filter status + list jadwal
  Widget _buildContentView(PerawatanProvider provider) {
    List<SiklusTanam> daftarSiklus = const [];
    try {
      daftarSiklus = context.watch<SiklusProvider>().siklusList;
    } catch (_) {}

    final selectedSiklus = daftarSiklus.where((s) => s.idSiklus == _selectedSiklusId).firstOrNull;

    // Filter siklus terlebih dahulu (FR-14)
    final baseList = _selectedSiklusId == null
        ? provider.jadwalList
        : provider.jadwalList
            .where((j) => j.idSiklus == _selectedSiklusId)
            .toList();

    // Terapkan filter status
    final List<JadwalPerawatan> filteredList;
    if (_filterStatus == 'Belum') {
      filteredList = baseList.where((j) => j.status == StatusPelaksanaan.belum).toList();
    } else if (_filterStatus == 'Selesai') {
      filteredList = baseList.where((j) => j.status == StatusPelaksanaan.selesai).toList();
    } else if (_filterStatus == 'Ditunda') {
      filteredList = baseList.where((j) => j.status == StatusPelaksanaan.ditunda).toList();
    } else {
      filteredList = baseList;
    }

    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        // 1. Ringkasan statistik status
        SliverToBoxAdapter(
          child: _buildStatistikHeader(provider),
        ),

        // 1b. Filter Siklus Tanam (FR-14)
        if (daftarSiklus.isNotEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screenPadding,
                AppSpacing.p4,
                AppSpacing.screenPadding,
                AppSpacing.p4,
              ),
              child: DropdownButtonFormField<int?>(
                initialValue: daftarSiklus.any((s) => s.idSiklus == _selectedSiklusId)
                    ? _selectedSiklusId
                    : null,
                isExpanded: true,
                decoration: InputDecoration(
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  prefixIcon: const Icon(
                    Icons.spa_outlined,
                    size: 20,
                    color: AppColors.primary,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: AppSpacing.roundedCard,
                    borderSide: const BorderSide(color: AppColors.divider),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: AppSpacing.roundedCard,
                    borderSide: const BorderSide(color: AppColors.divider),
                  ),
                ),
                items: [
                  const DropdownMenuItem<int?>(
                    value: null,
                    child: Text(
                      'Semua Siklus Tanam',
                      style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                    ),
                  ),
                  ...daftarSiklus.map(
                    (s) => DropdownMenuItem<int?>(
                      value: s.idSiklus,
                      child: Text(
                        '${s.namaLahan} • ${s.komoditas} (${s.statusSiklus})',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                  ),
                ],
                onChanged: (val) => setState(() => _selectedSiklusId = val),
              ),
            ),
          ),

        if (selectedSiklus != null)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 4),
              child: Text(
                '${selectedSiklus.komoditas} • ${selectedSiklus.namaLahan} · '
                'Tanggal tanam ${selectedSiklus.formattedTanggalTanam}'
                '${selectedSiklus.isBerjalan ? (selectedSiklus.isRencanaTanamMendatang ? ' · Tanam ${selectedSiklus.hariMenujuTanam} hari lagi' : ' · ${selectedSiklus.hst} HST') : ''}',
                style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
              ),
            ),
          ),

        // 2. Filter chip bar
        SliverToBoxAdapter(
          child: _buildFilterBar(provider),
        ),

        // 3. Daftar jadwal
        if (filteredList.isEmpty)
          SliverFillRemaining(
            child: Center(
              child: Text(
                'Tidak ada jadwal dengan status "$_filterStatus"',
                style: AppTextStyles.cardSubtitle.copyWith(fontSize: 14),
              ),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screenPadding,
              0,
              AppSpacing.screenPadding,
              100, // ruang untuk FAB
            ),
            sliver: SliverList.separated(
              itemCount: filteredList.length,
              separatorBuilder: (_, _) =>
                  const SizedBox(height: AppSpacing.p12),
              itemBuilder: (context, index) {
                return _buildJadwalCard(filteredList[index]);
              },
            ),
          ),
      ],
    );
  }

  /// Ringkasan jumlah jadwal per status
  Widget _buildStatistikHeader(PerawatanProvider provider) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenPadding,
        AppSpacing.p16,
        AppSpacing.screenPadding,
        AppSpacing.p8,
      ),
      child: Row(
        children: [
          _buildStatCard(
            'Total',
            provider.jadwalList.length.toString(),
            AppColors.primary,
            Icons.calendar_today_outlined,
          ),
          const SizedBox(width: 8),
          _buildStatCard(
            'Belum',
            provider.jumlahBelum.toString(),
            const Color(0xFF757575),
            Icons.schedule_outlined,
          ),
          const SizedBox(width: 8),
          _buildStatCard(
            'Selesai',
            provider.jumlahSelesai.toString(),
            const Color(0xFF2E7D32),
            Icons.check_circle_outline,
          ),
          const SizedBox(width: 8),
          _buildStatCard(
            'Ditunda',
            provider.jumlahDitunda.toString(),
            const Color(0xFFE65100),
            Icons.update_outlined,
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard(
      String label, String count, Color color, IconData icon) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: AppSpacing.roundedCard,
          border: Border.all(color: color.withValues(alpha: 0.2)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 4,
              offset: const Offset(0, 1),
            ),
          ],
        ),
        child: Column(
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(height: 4),
            Text(
              count,
              style: AppTextStyles.cardTitle.copyWith(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
            Text(
              label,
              style: AppTextStyles.cardSubtitle.copyWith(fontSize: 10),
            ),
          ],
        ),
      ),
    );
  }

  /// Filter chip bar
  Widget _buildFilterBar(PerawatanProvider provider) {
    final filters = ['Semua', 'Belum', 'Selesai', 'Ditunda'];
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenPadding,
        AppSpacing.p8,
        AppSpacing.screenPadding,
        AppSpacing.p12,
      ),
      child: Row(
        children: filters.map((f) {
          final isSelected = _filterStatus == f;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilterChip(
              selected: isSelected,
              label: Text(f),
              labelStyle: AppTextStyles.chipText.copyWith(
                fontSize: 12,
                color: isSelected ? Colors.white : AppColors.textPrimary,
              ),
              backgroundColor: Colors.white,
              selectedColor: AppColors.primary,
              side: BorderSide(
                color: isSelected ? AppColors.primary : AppColors.divider,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              showCheckmark: false,
              onSelected: (_) {
                setState(() => _filterStatus = f);
              },
            ),
          );
        }).toList(),
      ),
    );
  }

  /// Tampilan saat belum ada jadwal
  Widget _buildEmptyView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.p32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: AppColors.chipGreenBg,
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Icon(
                Icons.calendar_today_outlined,
                size: 40,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: AppSpacing.p20),
            Text(
              'Belum Ada Jadwal',
              style: AppTextStyles.sectionTitle,
            ),
            const SizedBox(height: AppSpacing.p8),
            Text(
              'Tekan tombol "+ Tambah Jadwal" untuk\nmenambah jadwal perawatan lahan Anda.',
              textAlign: TextAlign.center,
              style: AppTextStyles.cardSubtitle.copyWith(fontSize: 14),
            ),
          ],
        ),
      ),
    );
  }

  /// Kartu jadwal perawatan individual
  Widget _buildJadwalCard(JadwalPerawatan jadwal) {
    final statusColor = switch (jadwal.status) {
      StatusPelaksanaan.belum => const Color(0xFF757575),
      StatusPelaksanaan.selesai => const Color(0xFF2E7D32),
      StatusPelaksanaan.ditunda => const Color(0xFFE65100),
    };

    final statusBgColor = switch (jadwal.status) {
      StatusPelaksanaan.belum => const Color(0xFFF5F5F5),
      StatusPelaksanaan.selesai => const Color(0xFFE8F5E9),
      StatusPelaksanaan.ditunda => const Color(0xFFFFF3E0),
    };

    final statusIcon = switch (jadwal.status) {
      StatusPelaksanaan.belum => Icons.schedule_outlined,
      StatusPelaksanaan.selesai => Icons.check_circle_outline,
      StatusPelaksanaan.ditunda => Icons.update_outlined,
    };

    final isHighlighted =
        widget.highlightedJadwalId != null && jadwal.id == widget.highlightedJadwalId;

    return Container(
      decoration: BoxDecoration(
        color: isHighlighted ? AppColors.chipGreenBg.withValues(alpha: 0.45) : Colors.white,
        borderRadius: AppSpacing.roundedCard,
        border: isHighlighted
            ? Border.all(color: AppColors.primary, width: 1.8)
            : (jadwal.isJatuhTempo && jadwal.status != StatusPelaksanaan.selesai
                ? Border.all(color: AppColors.error.withValues(alpha: 0.4))
                : null),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: AppSpacing.roundedCard,
        child: InkWell(
          borderRadius: AppSpacing.roundedCard,
          onTap: () => _ubahStatusPelaksanaan(jadwal),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.p16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    // Ikon jenis perawatan
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: AppColors.chipGreenBg,
                        borderRadius:
                            BorderRadius.circular(AppSpacing.radiusCard),
                      ),
                      child: Center(
                        child: Text(
                          jadwal.jenisIcon,
                          style: const TextStyle(fontSize: 22),
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.p12),

                    // Info jadwal
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            jadwal.namaKegiatan,
                            style: AppTextStyles.cardTitle.copyWith(
                              fontSize: 14,
                              decoration:
                                  jadwal.status == StatusPelaksanaan.selesai
                                      ? TextDecoration.lineThrough
                                      : null,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${jadwal.namaLahan} • ${jadwal.jenisPerawatan}',
                            style: AppTextStyles.cardSubtitle
                                .copyWith(fontSize: 11.5),
                          ),
                        ],
                      ),
                    ),

                    IconButton(
                      icon: const Icon(Icons.edit_outlined, size: 20, color: AppColors.primary),
                      tooltip: 'Edit Jadwal',
                      onPressed: () => _bukaEditJadwal(jadwal),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_outline, size: 20, color: AppColors.error),
                      tooltip: 'Hapus Jadwal',
                      onPressed: () => _konfirmasiHapus(jadwal),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.p8),

                if (context.watch<PerawatanProvider>().statusLokal(jadwal.id) case final String state)
                  Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(
                    switch (state) {
                      'pending' => 'Menunggu dikirim',
                      'sending' => 'Sedang mengirim',
                      'failed' => 'Belum terkirim — tersimpan di HP',
                      'conflict' => 'Perlu perhatian: jadwal berubah di server',
                      'synced' => 'Berhasil dikirim',
                      _ => 'Tersimpan di HP',
                    }, style: const TextStyle(color: Colors.deepOrange, fontWeight: FontWeight.w600))),

                // Baris info tanggal dan aksi
                Row(
                  children: [
                    Expanded(child: Wrap(
                      spacing: 4,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                    // Tanggal pelaksanaan
                    Icon(
                      Icons.calendar_today_outlined,
                      size: 12,
                      color: AppColors.textSecondary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      jadwal.tanggalFormatted,
                      style: AppTextStyles.cardSubtitle.copyWith(
                        fontSize: 11.5,
                        decoration: jadwal.status == StatusPelaksanaan.ditunda
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                    ),

                    // Tanggal tunda (jika ada)
                    if (jadwal.status == StatusPelaksanaan.ditunda &&
                        jadwal.tanggalDitundaFormatted != null) ...[
                      const SizedBox(width: 6),
                      const Icon(Icons.arrow_forward,
                          size: 12, color: Color(0xFFE65100)),
                      const SizedBox(width: 4),
                      Text(
                        jadwal.tanggalDitundaFormatted!,
                        style: AppTextStyles.chipText.copyWith(
                          fontSize: 11.5,
                          color: const Color(0xFFE65100),
                        ),
                      ),
                    ],

                    // HST info (jika jadwal otomatis)
                    if (jadwal.hstPengingat != null) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.chipGreenBg,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '${jadwal.hstPengingat} HST',
                          style: AppTextStyles.chipText.copyWith(
                            fontSize: 10,
                            color: AppColors.chipGreenText,
                          ),
                        ),
                      ),
                    ],

                      ],
                    )),
                    const SizedBox(width: 8),
                    Tooltip(
                      message: 'Ubah status perawatan',
                      child: Material(
                        color: statusBgColor,
                        borderRadius: BorderRadius.circular(20),
                        child: InkWell(
                          onTap: () => _ubahStatusPelaksanaan(jadwal),
                          borderRadius: BorderRadius.circular(20),
                          child: Container(
                            constraints: const BoxConstraints(minHeight: 40),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: statusColor.withValues(alpha: 0.3)),
                            ),
                            child: Row(mainAxisSize: MainAxisSize.min, children: [
                              Icon(statusIcon, size: 14, color: statusColor),
                              const SizedBox(width: 4),
                              Text(jadwal.status.label, style: AppTextStyles.chipText.copyWith(fontSize: 11, color: statusColor)),
                              Icon(Icons.arrow_drop_down, size: 18, color: statusColor),
                            ]),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),

                // Catatan (jika ada)
                if (jadwal.catatan != null &&
                    jadwal.catatan!.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.p6),
                  Text(
                    'Catatan: ${jadwal.catatan}',
                    style: AppTextStyles.cardSubtitle.copyWith(
                      fontSize: 11,
                      fontStyle: FontStyle.italic,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],

                // Waktu sumber info (jika jadwal otomatis)
                if (jadwal.isOtomatis && jadwal.waktuSumber != null) ...[
                  const SizedBox(height: AppSpacing.p4),
                  Row(
                    children: [
                      const Icon(Icons.info_outline,
                          size: 12, color: AppColors.textSecondary),
                      const SizedBox(width: 4),
                      Text(
                        'Rekomendasi: ${jadwal.waktuSumber}',
                        style: AppTextStyles.cardSubtitle
                            .copyWith(fontSize: 10),
                      ),
                    ],
                  ),
                ],

                // Badge jatuh tempo
                if (jadwal.isJatuhTempo &&
                    jadwal.status == StatusPelaksanaan.belum) ...[
                  const SizedBox(height: AppSpacing.p6),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.error.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.warning_amber_outlined,
                            size: 13, color: AppColors.error),
                        const SizedBox(width: 4),
                        Text(
                          'Sudah jatuh tempo!',
                          style: AppTextStyles.chipText.copyWith(
                            fontSize: 10.5,
                            color: AppColors.error,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
