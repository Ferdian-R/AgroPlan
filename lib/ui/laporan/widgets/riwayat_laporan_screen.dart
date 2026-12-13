import 'package:flutter/material.dart';
import 'package:agroplan/ui/core/widgets/app_photo_image.dart';
import 'package:agroplan/ui/core/widgets/load_error_view.dart';
import 'package:provider/provider.dart';
import 'package:agroplan/domain/models/laporan_kondisi.dart';
import 'package:agroplan/domain/models/siklus_tanam.dart';
import 'package:agroplan/ui/lahan/view_models/siklus_provider.dart';
import 'package:agroplan/ui/laporan/view_models/laporan_provider.dart';
import 'package:agroplan/ui/core/theme/app_colors.dart';
import 'package:agroplan/ui/core/widgets/laporan_card.dart';
import 'package:agroplan/ui/laporan/widgets/tambah_laporan_screen.dart';

/// Screen 1: Riwayat Pemantauan Kondisi Lahan (Modul 2)
/// Menampilkan daftar observasi, filter jenis kondisi, metrik, dan menerima feedback dari Screen 2.
class RiwayatLaporanScreen extends StatefulWidget {
  final int? initialSiklusId;

  const RiwayatLaporanScreen({super.key, this.initialSiklusId});

  @override
  State<RiwayatLaporanScreen> createState() => _RiwayatLaporanScreenState();
}

class _RiwayatLaporanScreenState extends State<RiwayatLaporanScreen> {
  String _selectedFilter = 'Semua';
  int? _selectedSiklusId;

  @override
  void initState() {
    super.initState();
    _selectedSiklusId = widget.initialSiklusId;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.homeBackground,
      appBar: AppBar(
        title: const Text('Monitoring Kondisi Lahan', style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        elevation: 0,
        foregroundColor: AppColors.textPrimary,
      ),
      body: Consumer<LaporanProvider>(
        builder: (context, provider, _) {
          if (provider.laporanList.isEmpty && provider.isLoading) {
            return const Center(child: CircularProgressIndicator());
          }
          if (provider.laporanList.isEmpty && provider.errorMessage != null) {
            return LoadErrorView(label: 'Riwayat laporan', onRetry: provider.loadDaftarLaporan);
          }
          List<SiklusTanam> daftarSiklus = const [];
          try {
            daftarSiklus = context.watch<SiklusProvider>().siklusList;
          } catch (_) {}

          final baseBySiklus = _selectedSiklusId == null
              ? provider.laporanList
              : provider.laporanList
                  .where((l) => l.idSiklus == _selectedSiklusId)
                  .toList();
          final filteredList = provider.filterByJenisKondisi(
            _selectedFilter,
            idSiklus: _selectedSiklusId,
          );

          final countBermasalah =
              baseBySiklus.where((l) => l.isBermasalah).length;
          final countHama = baseBySiklus.where((l) => l.jenisKondisi.toLowerCase().contains('hama')).length;
          final countKering = baseBySiklus.where((l) => l.jenisKondisi.toLowerCase().contains('kering')).length;
          final countBanjir = baseBySiklus.where((l) => l.jenisKondisi.toLowerCase().contains('banjir')).length;
          final countNormal = baseBySiklus.where((l) => l.isNormal).length;
          final countLainnya = baseBySiklus.where((l) => l.jenisKondisi.toLowerCase() == 'lainnya').length;

          return RefreshIndicator(
            onRefresh: () => provider.loadDaftarLaporan(),
            color: AppColors.primary,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                // 1. Kartu Ringkasan Metrik
                _buildMetricCards(baseBySiklus.length, countBermasalah),
                const SizedBox(height: 12),

                // Filter Siklus Tanam (FR-09: Riwayat laporan untuk satu siklus tanam)
                if (daftarSiklus.isNotEmpty) ...[
                  DropdownButtonFormField<int?>(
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
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: AppColors.divider),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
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
                  const SizedBox(height: 12),
                ],

                // Filter Chips berdasarkan Jenis Kondisi
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _buildFilterChip('Semua', baseBySiklus.length),
                      const SizedBox(width: 8),
                      _buildFilterChip('Hama', countHama, const Color(0xFFD32F2F)),
                      const SizedBox(width: 8),
                      _buildFilterChip('Kekeringan', countKering, const Color(0xFFF57C00)),
                      const SizedBox(width: 8),
                      _buildFilterChip('Banjir', countBanjir, const Color(0xFF1976D2)),
                      const SizedBox(width: 8),
                      _buildFilterChip('Normal', countNormal, const Color(0xFF388E3C)),
                      const SizedBox(width: 8),
                      _buildFilterChip('Lainnya', countLainnya, const Color(0xFF7B1FA2)),
                    ],
                  ),
                ),
              const SizedBox(height: 16),

              // 2. Daftar Laporan
              if (filteredList.isEmpty)
                _buildEmptyState()
              else
                ...filteredList.map((item) => LaporanCard(
                      laporan: item,
                      syncStatus: switch (provider.statusLokal(item.id)) {
                        'pending' => 'Menunggu dikirim',
                        'sending' => 'Sedang mengirim',
                        'failed' => 'Belum terkirim — tersimpan di HP',
                        'conflict' => 'Perlu perhatian: data di server berubah',
                        'synced' => 'Berhasil dikirim',
                        'archived' => 'Disimpan di HP — tidak dikirim',
                        _ => null,
                      },
                      onTap: () => _bukaDetailLaporan(item),
                      onEdit: item.id < 0 ? null : () => _editLaporan(item),
                      onDelete: item.id < 0 ? null : () => _konfirmasiHapusLaporan(item),
                    )),
              const SizedBox(height: 70), // Ruang untuk FAB
            ],
          ),
        );
      },
    ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab_laporan',
        onPressed: _tambahLaporanBaru,
        backgroundColor: AppColors.primary,
        icon: const Icon(Icons.add_photo_alternate_outlined, color: Colors.white),
        label: const Text('Lapor Kondisi', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
      ),
    );
  }

  // ─── Header Kartu Metrik ───
  Widget _buildMetricCards(int total, int bermasalah) {
    return Row(
      children: [
        Expanded(child: _metricBox('Total Laporan', '$total', Colors.white, AppColors.textPrimary)),
        const SizedBox(width: 12),
        Expanded(
          child: _metricBox(
            'Kondisi Bermasalah',
            '$bermasalah',
            bermasalah > 0 ? const Color(0xFFFFEBEE) : Colors.white,
            bermasalah > 0 ? const Color(0xFFD32F2F) : AppColors.textPrimary,
          ),
        ),
      ],
    );
  }

  Widget _metricBox(String title, String value, Color bg, Color textColor) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
          const SizedBox(height: 4),
          Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: textColor)),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label, int count, [Color? color]) {
    final isSelected = _selectedFilter == label;
    final activeColor = color ?? AppColors.primary;
    return FilterChip(
      label: Text('$label ($count)'),
      selected: isSelected,
      onSelected: (_) => setState(() => _selectedFilter = label),
      selectedColor: activeColor.withValues(alpha: 0.15),
      backgroundColor: Colors.white,
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
        color: isSelected ? activeColor : AppColors.textPrimary,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: isSelected ? activeColor : AppColors.divider),
      ),
    );
  }

  Widget _buildEmptyState() {
    return const Center(
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: 40),
        child: Column(
          children: [
            Icon(Icons.assignment_turned_in_outlined, size: 48, color: AppColors.primary),
            SizedBox(height: 12),
            Text('Belum ada laporan kondisi', style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
            SizedBox(height: 4),
            Text('Ketuk tombol di bawah untuk melaporkan kondisi tanaman.',
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
          ],
        ),
      ),
    );
  }

 
  Future<void> _tambahLaporanBaru() async {
    final siklus = context.read<SiklusProvider>().siklusList
        .where((item) => item.idSiklus == _selectedSiklusId && item.isBerjalan)
        .firstOrNull;
    await Navigator.push<LaporanKondisi>(
      context,
      MaterialPageRoute(
        builder: (_) => TambahLaporanScreen(
          initialLahanId: siklus?.idLahan,
          initialSiklusId: siklus?.idSiklus,
        ),
      ),
    );
  }

  Future<void> _editLaporan(LaporanKondisi laporan) async {
    final resultLaporan = await Navigator.push<LaporanKondisi>(
      context,
      MaterialPageRoute(
        builder: (_) => TambahLaporanScreen(laporanToEdit: laporan),
      ),
    );

    if (resultLaporan != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Laporan "${resultLaporan.jenisKondisi}" pada ${resultLaporan.namaLahan} berhasil diperbarui.'),
          backgroundColor: AppColors.primary,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _bukaDetailLaporan(LaporanKondisi laporan) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      backgroundColor: Colors.white,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Row(
                  children: [
                    Icon(laporan.iconJenisKondisi, color: laporan.warnaKondisi),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text('Detail Laporan - ${laporan.jenisKondisi}',
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    ),
                    if (laporan.isBermasalah)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFEBEE),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text(
                          'Perlu Penanganan',
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFFD32F2F)),
                        ),
                      ),
                  ],
                ),
                const Divider(height: 24),
                if (laporan.hasFoto) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: SizedBox(
                      width: double.infinity,
                      height: 180,
                      child: _buildFotoDetail(laporan.fotoUrl!),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                Text('Lahan: ${laporan.namaLahan}', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                const SizedBox(height: 6),
                Text('Tanggal: ${laporan.formattedTanggal}', style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
                const SizedBox(height: 10),
                const Text('Catatan Observasi:', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                const SizedBox(height: 4),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF9FAFB),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.divider),
                  ),
                  child: Text(
                    laporan.catatan,
                    style: const TextStyle(fontSize: 13, height: 1.4),
                  ),
                ),
                const SizedBox(height: 20),
                if (laporan.id > 0) ...[
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            Navigator.pop(ctx);
                            _editLaporan(laporan);
                          },
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          label: const Text('Ubah'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.primary,
                            side: const BorderSide(color: AppColors.primary),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            Navigator.pop(ctx);
                            _konfirmasiHapusLaporan(laporan);
                          },
                          icon: const Icon(Icons.delete_outline, size: 18),
                          label: const Text('Hapus'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.error,
                            side: const BorderSide(color: AppColors.error),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                ],
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(ctx),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    child: const Text('Tutup', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFotoDetail(String path) => AppPhotoImage(
        path: path,
        fallback: Container(
          color: Colors.grey.shade200,
          child: const Center(
            child: Icon(Icons.broken_image_outlined, color: Colors.grey, size: 36),
          ),
        ),
      );

  Future<void> _konfirmasiHapusLaporan(LaporanKondisi laporan) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Laporan?'),
        content: Text('Laporan "${laporan.jenisKondisi}" pada ${laporan.namaLahan} akan dihapus permanen.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      final provider = context.read<LaporanProvider>();
      final success = await provider.hapusLaporan(laporan.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            success
                ? 'Laporan berhasil dihapus.'
                : (provider.errorMessage ?? 'Gagal menghapus laporan.'),
          ),
          backgroundColor: success ? AppColors.primary : AppColors.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }
}
