import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:agroplan/domain/models/referensi_komoditas.dart';
import 'package:agroplan/domain/models/lahan.dart';
import 'package:agroplan/domain/models/siklus_tanam.dart';
import 'package:agroplan/ui/lahan/view_models/lahan_provider.dart';
import 'package:agroplan/ui/lahan/view_models/siklus_provider.dart';
import 'package:agroplan/ui/perawatan/view_models/perawatan_provider.dart';
import 'package:agroplan/ui/core/theme/app_colors.dart';
import 'package:agroplan/ui/core/theme/app_spacing.dart';
import 'package:agroplan/ui/core/theme/app_text_styles.dart';

/// Layar Estimasi Hasil Panen (Modul 3).
///
/// Logika & Aturan:
/// - Estimasi (ton) = Luas (ha) × Produktivitas (ton/ha)
/// - Mode 1: Hitung dari data Lahan terdaftar
/// - Mode 2: Kalkulator mandiri / simulasi bebas
class EstimasiPanenScreen extends StatefulWidget {
  final Lahan? lahanAwal;

  const EstimasiPanenScreen({
    super.key,
    this.lahanAwal,
  });

  @override
  State<EstimasiPanenScreen> createState() => _EstimasiPanenScreenState();
}

class _EstimasiPanenScreenState extends State<EstimasiPanenScreen> {
  // Mode: 0 = Dari Lahan Terdaftar, 1 = Simulasi Bebas
  int _tabMode = 0;

  // State Mode 1: Siklus Aktif / Lahan Terdaftar
  SiklusTanam? _selectedSiklus;
  Lahan? _selectedLahan;

  // State Mode 2: Simulasi Bebas
  String _selectedKomoditasSimulasi = 'Padi';
  final _luasSimulasiController = TextEditingController(text: '1.0');

  @override
  void initState() {
    super.initState();
    _selectedLahan = widget.lahanAwal;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final lahanProvider = context.read<LahanProvider>();
      if (_selectedLahan == null && lahanProvider.lahanList.isNotEmpty) {
        setState(() {
          _selectedLahan = lahanProvider.lahanList.first;
        });
      }
    });
  }

  @override
  void dispose() {
    _luasSimulasiController.dispose();
    super.dispose();
  }

  /// Dialog informasi bantuan perhitungan estimasi panen
  void _tampilkanDialogInformasi(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        title: Row(
          children: [
            const Icon(Icons.info_outline, color: AppColors.primary),
            const SizedBox(width: 8),
            Text(
              'Informasi Estimasi',
              style: AppTextStyles.cardTitle.copyWith(fontSize: 16),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Metode Perhitungan:',
              style: AppTextStyles.cardTitle.copyWith(fontSize: 13),
            ),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.chipGreenBg,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text(
                'Estimasi (ton) = Luas Lahan (ha) × Produktivitas (ton/ha)',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primary,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Catatan:\nPerhitungan ini merupakan proyeksi rata-rata hasil panen untuk membantu perencanaan. Hasil panen aktual di lapangan dapat bervariasi bergantung pada cuaca, kondisi tanah, pengairan, dan pemeliharaan tanaman.',
              style: AppTextStyles.cardSubtitle.copyWith(
                fontSize: 12,
                height: 1.4,
              ),
            ),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: const Text('Mengerti'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lahanProvider = context.watch<LahanProvider>();
    final siklusProvider = context.watch<SiklusProvider>();
    final daftarLahan = lahanProvider.lahanList;
    final daftarSiklusAktif = siklusProvider.siklusList
        .where((s) => s.isBerjalan)
        .toList();

    return Scaffold(
      backgroundColor: AppColors.homeBackground,
      appBar: AppBar(
        title: Text(
          'Estimasi Hasil Panen',
          style: AppTextStyles.sectionTitle.copyWith(fontSize: 18),
        ),
        backgroundColor: Colors.white,
        foregroundColor: AppColors.textPrimary,
        elevation: 0.5,
        actions: [
          IconButton(
            icon: const Icon(Icons.info_outline, color: AppColors.primary),
            tooltip: 'Informasi Perhitungan',
            onPressed: () => _tampilkanDialogInformasi(context),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.screenPadding),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ═══════ HEADER INFO BANNER ═══════
            _buildInfoBanner(),
            const SizedBox(height: AppSpacing.p16),

            // ═══════ TAB PEMILIH MODE ═══════
            _buildModeSelector(),
            const SizedBox(height: AppSpacing.p16),

            if (_tabMode == 0) ...[
              // MODE 1: DARI SIKLUS AKTIF / LAHAN TERDAFTAR (PRD 2.5.2)
              _buildModeSiklusAktif(daftarSiklusAktif, daftarLahan),
            ] else ...[
              // MODE 2: SIMULASI MANDIRI
              _buildModeSimulasi(),
            ],

            const SizedBox(height: AppSpacing.p24),

            // ═══════ TABEL REFERENSI PRODUKTIVITAS ═══════
            _buildTabelReferensi(),
            const SizedBox(height: AppSpacing.p24),
          ],
        ),
      ),
    );
  }

  // ──────────────── Info Banner ────────────────
  Widget _buildInfoBanner() {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.p14),
      decoration: BoxDecoration(
        color: AppColors.chipGreenBg,
        borderRadius: AppSpacing.roundedCard,
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.25)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.lightbulb_outline_rounded,
            color: AppColors.primary,
            size: 22,
          ),
          const SizedBox(width: AppSpacing.p10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Estimasi Hasil Panen',
                  style: AppTextStyles.cardTitle.copyWith(
                    fontSize: 13,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Perkiraan panen dihitung dari luas dan produktivitas acuan. Referensi produktivitas masih awal dan belum diverifikasi.',
                  style: AppTextStyles.cardSubtitle.copyWith(
                    fontSize: 12,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ──────────────── Pemilih Mode Tab ────────────────
  Widget _buildModeSelector() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: AppSpacing.roundedCard,
        border: Border.all(color: AppColors.divider),
      ),
      child: Row(
        children: [
          Expanded(
            child: _buildTabButton(
              title: 'Dari Lahan Saya',
              icon: Icons.yard_outlined,
              isSelected: _tabMode == 0,
              onTap: () => setState(() => _tabMode = 0),
            ),
          ),
          Expanded(
            child: _buildTabButton(
              title: 'Kalkulator Bebas',
              icon: Icons.calculate_outlined,
              isSelected: _tabMode == 1,
              onTap: () => setState(() => _tabMode = 1),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabButton({
    required String title,
    required IconData icon,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 18,
              color: isSelected ? Colors.white : AppColors.textSecondary,
            ),
            const SizedBox(width: 6),
            Text(
              title,
              style: AppTextStyles.cardTitle.copyWith(
                fontSize: 13,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                color: isSelected ? Colors.white : AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ──────────────── MODE 1: Siklus Tanam Aktif (PRD 2.5 & FR-16) ────────────────
  Widget _buildModeSiklusAktif(
    List<SiklusTanam> daftarSiklusAktif,
    List<Lahan> daftarLahan,
  ) {
    if (daftarSiklusAktif.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(AppSpacing.p20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: AppSpacing.roundedCard,
          border: Border.all(color: AppColors.divider),
        ),
        child: Column(
          children: [
            const Icon(Icons.spa_outlined, size: 48, color: AppColors.iconMuted),
            const SizedBox(height: 12),
            Text(
              'Belum ada siklus tanam aktif',
              style: AppTextStyles.cardTitle,
            ),
            const SizedBox(height: 6),
            Text(
              'Mulai siklus tanam pada salah satu lahan agar estimasi dihitung otomatis dari luas lahan (ha) dan komoditas siklus, atau gunakan Kalkulator Bebas.',
              textAlign: TextAlign.center,
              style: AppTextStyles.cardSubtitle,
            ),
          ],
        ),
      );
    }

    // Pilih siklus aktif (prioritas lahanAwal jika dikirim, lalu _selectedSiklus)
    SiklusTanam siklus;
    if (_selectedSiklus != null &&
        daftarSiklusAktif.any((s) => s.idSiklus == _selectedSiklus!.idSiklus)) {
      siklus = daftarSiklusAktif.firstWhere(
        (s) => s.idSiklus == _selectedSiklus!.idSiklus,
      );
    } else if (_selectedLahan != null &&
        daftarSiklusAktif.any((s) => s.idLahan == _selectedLahan!.idLahan)) {
      siklus = daftarSiklusAktif.firstWhere(
        (s) => s.idLahan == _selectedLahan!.idLahan,
      );
    } else {
      siklus = daftarSiklusAktif.first;
    }

    Lahan? lahanTerkait;
    for (final l in daftarLahan) {
      if (l.idLahan == siklus.idLahan) {
        lahanTerkait = l;
        break;
      }
    }

    final komoditas = siklus.komoditas;
    final luasHa = lahanTerkait?.luasLahan ?? 0.0;
    final referensi = PerawatanProvider.getReferensiKomoditas(komoditas);
    final hasilEstimasi = luasHa > 0
        ? PerawatanProvider.hitungEstimasi(
            komoditas: komoditas,
            luasHa: luasHa,
          )
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Dropdown Pemilihan Siklus Tanam Aktif
        Container(
          padding: const EdgeInsets.all(AppSpacing.p16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: AppSpacing.roundedCard,
            border: Border.all(color: AppColors.divider),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Pilih Siklus Tanam Aktif', style: AppTextStyles.cardTitle),
              const SizedBox(height: AppSpacing.p8),
              DropdownButtonFormField<int>(
                initialValue: siklus.idSiklus,
                isExpanded: true,
                decoration: InputDecoration(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: AppSpacing.roundedButton,
                    borderSide: const BorderSide(color: AppColors.divider),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: AppSpacing.roundedButton,
                    borderSide: const BorderSide(color: AppColors.divider),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: AppSpacing.roundedButton,
                    borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
                  ),
                  prefixIcon: const Icon(Icons.spa_outlined, color: AppColors.primary),
                ),
                items: daftarSiklusAktif.map((s) {
                  Lahan? l;
                  for (final item in daftarLahan) {
                    if (item.idLahan == s.idLahan) {
                      l = item;
                      break;
                    }
                  }
                  final luasLabel = l != null ? ' (${l.luasFormatted})' : '';
                  return DropdownMenuItem<int>(
                    value: s.idSiklus,
                    child: Text(
                      '${s.namaLahan} • ${s.komoditas}$luasLabel',
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.cardTitle.copyWith(
                        fontSize: 14,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  );
                }).toList(),
                onChanged: (val) {
                  if (val != null) {
                    setState(() {
                      _selectedSiklus = daftarSiklusAktif.firstWhere(
                        (s) => s.idSiklus == val,
                      );
                    });
                  }
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.p16),

        // Hasil Perhitungan Siklus Terpilih
        _buildHasilKalkulasiCard(
          komoditas: komoditas,
          luasHa: luasHa,
          referensi: referensi,
          hasilTon: hasilEstimasi,
        ),
      ],
    );
  }

  // ──────────────── MODE 2: Simulasi Bebas ────────────────
  Widget _buildModeSimulasi() {
    final double? luasInput = double.tryParse(
      _luasSimulasiController.text.replaceAll(',', '.'),
    );
    final referensi = PerawatanProvider.getReferensiKomoditas(
      _selectedKomoditasSimulasi,
    );
    final double? hasilTon = (luasInput != null && referensi != null)
        ? luasInput * referensi.produktivitas
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(AppSpacing.p16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: AppSpacing.roundedCard,
            border: Border.all(color: AppColors.divider),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Parameter Simulasi', style: AppTextStyles.cardTitle),
              const SizedBox(height: AppSpacing.p12),

              // Dropdown Komoditas
              Text(
                'Komoditas Pertanian',
                style: AppTextStyles.cardSubtitle.copyWith(fontSize: 13),
              ),
              const SizedBox(height: 6),
              DropdownButtonFormField<String>(
                initialValue: _selectedKomoditasSimulasi,
                decoration: InputDecoration(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: AppSpacing.roundedButton,
                    borderSide: const BorderSide(color: AppColors.divider),
                  ),
                  prefixIcon: const Icon(Icons.grass_outlined, color: AppColors.primary),
                ),
                items: PerawatanProvider.daftarKomoditas.map((k) {
                  return DropdownMenuItem<String>(
                    value: k.nama,
                    child: Text(
                      '${k.nama} (${k.produktivitas} ton/ha)',
                      style: AppTextStyles.cardTitle.copyWith(
                        fontSize: 14,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  );
                }).toList(),
                onChanged: (val) {
                  if (val != null) {
                    setState(() => _selectedKomoditasSimulasi = val);
                  }
                },
              ),
              const SizedBox(height: AppSpacing.p16),

              // Input Luas Lahan (ha)
              Text(
                'Luas Lahan (Hektare / ha)',
                style: AppTextStyles.cardSubtitle.copyWith(fontSize: 13),
              ),
              const SizedBox(height: 6),
              TextFormField(
                controller: _luasSimulasiController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  hintText: 'Contoh: 0.5 atau 2.0',
                  suffixText: 'ha',
                  suffixStyle: AppTextStyles.cardTitle.copyWith(
                    color: AppColors.primary,
                    fontWeight: FontWeight.bold,
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: AppSpacing.roundedButton,
                    borderSide: const BorderSide(color: AppColors.divider),
                  ),
                  prefixIcon: const Icon(Icons.square_foot_outlined, color: AppColors.primary),
                ),
                onChanged: (_) {
                  setState(() {});
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.p16),

        // Hasil Perhitungan Simulasi
        _buildHasilKalkulasiCard(
          komoditas: _selectedKomoditasSimulasi,
          luasHa: luasInput ?? 0.0,
          referensi: referensi,
          hasilTon: hasilTon,
        ),
      ],
    );
  }

  // ──────────────── Kartu Tampilan Hasil Kalkulasi ────────────────
  Widget _buildHasilKalkulasiCard({
    required String komoditas,
    required double luasHa,
    required ReferensiKomoditas? referensi,
    required double? hasilTon,
  }) {
    const warningColor = Color(0xFFE65100);

    if (referensi == null || hasilTon == null || luasHa <= 0) {
      return Container(
        padding: const EdgeInsets.all(AppSpacing.p20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: AppSpacing.roundedCard,
          border: Border.all(color: AppColors.divider),
        ),
        child: Column(
          children: [
            const Icon(
              Icons.warning_amber_rounded,
              color: warningColor,
              size: 40,
            ),
            const SizedBox(height: 10),
            Text(
              'Estimasi Belum Dapat Dihitung',
              style: AppTextStyles.cardTitle.copyWith(
                color: warningColor,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              referensi == null
                  ? 'Data produktivitas untuk komoditas "$komoditas" belum tersedia.'
                  : 'Pastikan luas lahan diisi dengan angka positif yang valid.',
              textAlign: TextAlign.center,
              style: AppTextStyles.cardSubtitle,
            ),
          ],
        ),
      );
    }

    final double hasilKg = hasilTon * 1000;
    final double hasilKuintal = hasilTon * 10;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.p20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: AppSpacing.roundedCard,
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.06),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'PROYEKSI HASIL PANEN',
                style: AppTextStyles.cardSubtitle.copyWith(
                  fontSize: 11,
                  letterSpacing: 1.1,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textSecondary,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.chipGreenBg,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Text(
                  'Kalkulasi Otomatis',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: AppColors.chipGreenText,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.p14),

          // Angka Utama (Ton)
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                hasilTon.toStringAsFixed(3),
                style: const TextStyle(
                  fontSize: 38,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primary,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(width: 8),
              const Text(
                'Ton',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),

          // Konversi alternatif
          Text(
            '≈ ${hasilKg.toStringAsFixed(1)} kg  |  ≈ ${hasilKuintal.toStringAsFixed(2)} kuintal',
            style: AppTextStyles.cardSubtitle.copyWith(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: AppColors.textSecondary,
            ),
          ),
          const Divider(height: 28),

          // Rincian Kalkulasi Bersih & Esensial
          _buildDetailRow(
            label: 'Komoditas',
            value: referensi.nama,
          ),
          const SizedBox(height: 8),
          _buildDetailRow(
            label: 'Luas Lahan',
            value: '${luasHa.toStringAsFixed(2)} ha',
          ),
          const SizedBox(height: 8),
          _buildDetailRow(
            label: 'Rata-rata Produktivitas',
            value: '${referensi.produktivitas} ton/ha',
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow({
    required String label,
    required String value,
    Color? valueColor,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: AppTextStyles.cardSubtitle.copyWith(fontSize: 13),
        ),
        Text(
          value,
          style: AppTextStyles.cardTitle.copyWith(
            fontSize: 13,
            color: valueColor ?? AppColors.textPrimary,
          ),
        ),
      ],
    );
  }

  // ──────────────── Tabel Referensi Produktivitas Komoditas ────────────────
  Widget _buildTabelReferensi() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: AppSpacing.roundedCard,
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(AppSpacing.p16),
            child: Row(
              children: [
                const Icon(
                  Icons.table_chart_outlined,
                  size: 20,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Tabel Referensi Produktivitas',
                    style: AppTextStyles.cardTitle.copyWith(fontSize: 14),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: PerawatanProvider.daftarKomoditas.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final k = PerawatanProvider.daftarKomoditas[index];
              return Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.p16,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    Expanded(
                      flex: 4,
                      child: Text(
                        k.nama,
                        style: AppTextStyles.cardTitle.copyWith(
                          fontSize: 14,
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 3,
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: Text(
                          '${k.produktivitas} ton/ha',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.p12),
            child: Text(
              'Nilai produktivitas merupakan standar rata-rata hasil panen per hektar.',
              style: AppTextStyles.cardSubtitle.copyWith(
                fontSize: 11,
                fontStyle: FontStyle.italic,
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }
}
