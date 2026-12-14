import 'package:flutter/material.dart';
import 'package:agroplan/domain/models/jadwal_perawatan.dart';
import 'package:agroplan/domain/models/lahan.dart';
import 'package:agroplan/ui/core/theme/app_colors.dart';
import 'package:agroplan/ui/core/theme/app_spacing.dart';
import 'package:agroplan/ui/core/theme/app_text_styles.dart';
import 'package:agroplan/utils/validators.dart';

class TambahJadwalScreen extends StatefulWidget {
  final List<Lahan> daftarLahan;

  final JadwalPerawatan? jadwalToEdit;

  const TambahJadwalScreen({
    super.key,
    required this.daftarLahan,
    this.jadwalToEdit,
  });

  @override
  State<TambahJadwalScreen> createState() => _TambahJadwalScreenState();
}

class _TambahJadwalScreenState extends State<TambahJadwalScreen> {
  final _formKey = GlobalKey<FormState>();

  final _namaController = TextEditingController();
  final _catatanController = TextEditingController();
  final _jenisLainnyaController = TextEditingController();

  Lahan? _selectedLahan;
  String? _selectedJenis;
  DateTime? _selectedTanggal;

  bool _isLoading = false;
  bool _autoValidate = false;

  static int _idCounter = 0;

  @override
  void initState() {
    super.initState();
    if (widget.jadwalToEdit != null) {
      final j = widget.jadwalToEdit!;
      _namaController.text = j.namaKegiatan;
      _catatanController.text = j.catatan ?? '';
      if (JadwalPerawatan.daftarJenisPerawatan.contains(j.jenisPerawatan)) {
        _selectedJenis = j.jenisPerawatan;
      } else {
        _selectedJenis = 'Lainnya';
        _jenisLainnyaController.text = j.jenisPerawatan;
      }
      _selectedTanggal = j.tanggalPelaksanaan;

      try {
        _selectedLahan = widget.daftarLahan.firstWhere(
          (l) => l.idLahan == j.idLahan,
        );
      } catch (_) {
        if (widget.daftarLahan.isNotEmpty) {
          _selectedLahan = widget.daftarLahan.first;
        }
      }
    }
  }

  @override
  void dispose() {
    _namaController.dispose();
    _catatanController.dispose();
    _jenisLainnyaController.dispose();
    super.dispose();
  }

  Future<void> _pilihTanggal() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedTanggal ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 2),
      helpText: 'Pilih Tanggal Pelaksanaan',
      cancelText: 'Batal',
      confirmText: 'Pilih',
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

    if (picked != null) {
      setState(() => _selectedTanggal = picked);
    }
  }

  Future<void> _simpan() async {
    setState(() => _autoValidate = true);

    final isValid = _formKey.currentState?.validate() ?? false;

    final lahanError = Validators.requiredDropdown(
      _selectedLahan,
      fieldName: 'Lahan',
    );
    final tanggalError = Validators.futureDate(
      _selectedTanggal,
      fieldName: 'Tanggal pelaksanaan',
    );

    if (!isValid || lahanError != null || tanggalError != null) {
      return;
    }

    setState(() => _isLoading = true);

    await Future.delayed(const Duration(milliseconds: 600));

    if (!mounted) return;

    final jenisFinal = _selectedJenis == 'Lainnya'
        ? (_jenisLainnyaController.text.trim().isNotEmpty
            ? _jenisLainnyaController.text.trim()
            : 'Lainnya')
        : _selectedJenis!;

    if (widget.jadwalToEdit != null) {
      final updated = widget.jadwalToEdit!.copyWith(
        namaKegiatan: _namaController.text.trim(),
        idLahan: _selectedLahan!.idLahan,
        namaLahan: _selectedLahan!.namaLahan,
        jenisPerawatan: jenisFinal,
        tanggalPelaksanaan: _selectedTanggal!,
        catatan: _catatanController.text.trim().isEmpty
            ? null
            : _catatanController.text.trim(),
      );
      Navigator.pop(context, updated);
    } else {
      _idCounter++;
      final jadwalBaru = JadwalPerawatan(
        id: _idCounter,
        namaKegiatan: _namaController.text.trim(),
        idLahan: _selectedLahan!.idLahan,
        namaLahan: _selectedLahan!.namaLahan,
        jenisPerawatan: jenisFinal,
        tanggalPelaksanaan: _selectedTanggal!,
        catatan: _catatanController.text.trim().isEmpty
            ? null
            : _catatanController.text.trim(),
        tanggalDibuat: DateTime.now(),
      );
      Navigator.pop(context, jadwalBaru);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.jadwalToEdit != null;
    return Scaffold(
      backgroundColor: AppColors.homeBackground,
      appBar: AppBar(
        title: Text(
          isEdit ? 'Edit Jadwal' : 'Tambah Jadwal',
          style: AppTextStyles.sectionTitle.copyWith(fontSize: 18),
        ),
        backgroundColor: Colors.white,
        foregroundColor: AppColors.textPrimary,
        elevation: 0.5,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.screenPadding),
        child: Form(
          key: _formKey,
          autovalidateMode: _autoValidate
              ? AutovalidateMode.onUserInteraction
              : AutovalidateMode.disabled,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: AppSpacing.p8),

              _buildSectionLabel('Nama Kegiatan *'),
              const SizedBox(height: AppSpacing.p8),
              TextFormField(
                controller: _namaController,
                decoration: _inputDecoration(
                  hint: 'Contoh: Pemupukan Urea',
                  prefixIcon: Icons.edit_outlined,
                ),
                textInputAction: TextInputAction.next,
                validator: (value) => Validators.minLength(
                  value,
                  3,
                  fieldName: 'Nama kegiatan',
                ),
              ),
              const SizedBox(height: AppSpacing.p20),

              _buildSectionLabel('Pilih Lahan *'),
              const SizedBox(height: AppSpacing.p8),
              DropdownButtonFormField<Lahan>(
                initialValue: _selectedLahan,
                decoration: _inputDecoration(
                  hint: 'Pilih lahan',
                  prefixIcon: Icons.yard_outlined,
                ),
                items: widget.daftarLahan.map((lahan) {
                  return DropdownMenuItem<Lahan>(
                    value: lahan,
                    child: Text(
                      '${lahan.namaLahan} (${lahan.luasFormatted})',
                      style: AppTextStyles.cardTitle.copyWith(
                        fontSize: 14,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  );
                }).toList(),
                onChanged: isEdit ? null : (value) {
                  setState(() => _selectedLahan = value);
                },
                validator: (_) => Validators.requiredDropdown(
                  _selectedLahan,
                  fieldName: 'Lahan',
                ),
              ),
              const SizedBox(height: AppSpacing.p20),

              _buildSectionLabel('Jenis Perawatan *'),
              const SizedBox(height: AppSpacing.p8),
              DropdownButtonFormField<String>(
                initialValue: _selectedJenis,
                decoration: _inputDecoration(
                  hint: 'Pilih jenis perawatan',
                  prefixIcon: Icons.category_outlined,
                ),
                items: JadwalPerawatan.daftarJenisPerawatan.map((jenis) {
                  return DropdownMenuItem<String>(
                    value: jenis,
                    child: Text(
                      jenis,
                      style: AppTextStyles.cardTitle.copyWith(
                        fontSize: 14,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  );
                }).toList(),
                onChanged: (value) {
                  setState(() => _selectedJenis = value);
                },
                validator: (_) => Validators.requiredDropdown(
                  _selectedJenis,
                  fieldName: 'Jenis perawatan',
                ),
              ),

              if (_selectedJenis == 'Lainnya') ...[
                const SizedBox(height: AppSpacing.p12),
                _buildSectionLabel('Tuliskan Jenis Perawatan *'),
                const SizedBox(height: AppSpacing.p8),
                TextFormField(
                  controller: _jenisLainnyaController,
                  decoration: _inputDecoration(
                    hint: 'Contoh: Pembasmian Hama Wereng',
                    prefixIcon: Icons.edit_note_outlined,
                  ),
                  validator: (val) {
                    if (_selectedJenis == 'Lainnya') {
                      return Validators.minLength(val, 3, fieldName: 'Jenis perawatan');
                    }
                    return null;
                  },
                ),
              ],
              const SizedBox(height: AppSpacing.p20),

              _buildSectionLabel('Tanggal Pelaksanaan *'),
              const SizedBox(height: AppSpacing.p8),
              GestureDetector(
                onTap: _pilihTanggal,
                child: AbsorbPointer(
                  child: TextFormField(
                    decoration: _inputDecoration(
                      hint: 'Pilih tanggal',
                      prefixIcon: Icons.calendar_today_outlined,
                      suffixIcon: Icons.arrow_drop_down,
                    ).copyWith(
                      hintText: _selectedTanggal != null
                          ? _formatTanggal(_selectedTanggal!)
                          : 'Pilih tanggal',
                      hintStyle: _selectedTanggal != null
                          ? AppTextStyles.cardTitle.copyWith(
                              fontSize: 14,
                              fontWeight: FontWeight.w400,
                              color: AppColors.textPrimary,
                            )
                          : null,
                    ),
                    validator: (_) => Validators.futureDate(
                      _selectedTanggal,
                      fieldName: 'Tanggal pelaksanaan',
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.p20),

              _buildSectionLabel('Catatan (opsional)'),
              const SizedBox(height: AppSpacing.p8),
              TextFormField(
                controller: _catatanController,
                maxLines: 3,
                decoration: _inputDecoration(
                  hint: 'Tambahkan catatan perawatan...',
                  prefixIcon: Icons.note_alt_outlined,
                ),
                textInputAction: TextInputAction.done,
              ),
              const SizedBox(height: AppSpacing.p32),

              SizedBox(
                height: AppSpacing.buttonHeight48,
                child: FilledButton(
                  onPressed: _isLoading ? null : _simpan,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    disabledBackgroundColor: AppColors.primary.withValues(alpha: 0.6),
                    shape: RoundedRectangleBorder(
                      borderRadius: AppSpacing.roundedButton,
                    ),
                  ),
                  child: _isLoading
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          isEdit ? 'Simpan Perubahan' : 'Simpan',
                          style: AppTextStyles.authButton.copyWith(fontSize: 16),
                        ),
                ),
              ),
              const SizedBox(height: AppSpacing.p16),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionLabel(String text) {
    return Text(
      text,
      style: AppTextStyles.cardTitle.copyWith(fontSize: 14),
    );
  }

  InputDecoration _inputDecoration({
    required String hint,
    required IconData prefixIcon,
    IconData? suffixIcon,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: AppTextStyles.cardSubtitle.copyWith(fontSize: 14),
      prefixIcon: Icon(prefixIcon, color: AppColors.primary, size: 20),
      suffixIcon: suffixIcon != null
          ? Icon(suffixIcon, color: AppColors.textSecondary)
          : null,
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.p16,
        vertical: AppSpacing.p14,
      ),
      border: OutlineInputBorder(
        borderRadius: AppSpacing.roundedCard,
        borderSide: BorderSide(color: AppColors.divider),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: AppSpacing.roundedCard,
        borderSide: BorderSide(color: AppColors.divider),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: AppSpacing.roundedCard,
        borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: AppSpacing.roundedCard,
        borderSide: const BorderSide(color: AppColors.error),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: AppSpacing.roundedCard,
        borderSide: const BorderSide(color: AppColors.error, width: 1.5),
      ),
    );
  }

  String _formatTanggal(DateTime date) {
    const bulan = [
      '', 'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
      'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
    ];
    return '${date.day} ${bulan[date.month]} ${date.year}';
  }
}
