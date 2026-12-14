import 'package:flutter/material.dart';
import 'package:agroplan/ui/core/widgets/saving_indicator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:agroplan/domain/models/lahan.dart';
import 'package:agroplan/ui/core/widgets/app_photo_image.dart';
import 'package:agroplan/ui/lahan/view_models/lahan_provider.dart';
import 'package:agroplan/ui/core/theme/app_colors.dart';
import 'package:agroplan/ui/core/theme/app_spacing.dart';
import 'package:agroplan/ui/core/theme/app_text_styles.dart';
import 'package:agroplan/utils/validators.dart';
import 'package:agroplan/ui/core/widgets/jadwal_success_dialog.dart';
import 'package:agroplan/ui/core/widgets/offline_info_dialog.dart';
import 'package:agroplan/ui/core/widgets/offline_queue_dialog.dart';

class TambahLahanScreen extends StatefulWidget {
  final Lahan? lahanToEdit;

  const TambahLahanScreen({super.key, this.lahanToEdit});

  @override
  State<TambahLahanScreen> createState() => _TambahLahanScreenState();
}

class _TambahLahanScreenState extends State<TambahLahanScreen> {
  final _formKey = GlobalKey<FormState>();

  final _namaController = TextEditingController();
  final _luasController = TextEditingController();
  final _lokasiController = TextEditingController();

  String? _fotoPath;

  bool _isLoading = false;
  bool _autoValidate = false;

  final ImagePicker _imagePicker = ImagePicker();

  @override
  void initState() {
    super.initState();
    if (widget.lahanToEdit != null) {
      final l = widget.lahanToEdit!;
      _namaController.text = l.namaLahan;
      _luasController.text = l.luasLahan.toString().replaceAll('.', ',');
      _lokasiController.text = l.lokasi ?? '';
      _fotoPath = l.fotoUrl;
    }
  }

  @override
  void dispose() {
    _namaController.dispose();
    _luasController.dispose();
    _lokasiController.dispose();
    super.dispose();
  }

  Future<void> _pilihSumberFoto() async {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.p16),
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
                'Pilih Sumber Foto Lahan',
                style: AppTextStyles.sectionTitle.copyWith(fontSize: 16),
              ),
              const SizedBox(height: AppSpacing.p8),

              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.chipGreenBg,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.camera_alt_outlined, color: AppColors.primary),
                ),
                title: const Text('Ambil dari Kamera'),
                subtitle: const Text('Gunakan kamera ponsel untuk memotret lahan'),
                onTap: () {
                  Navigator.pop(ctx);
                  _ambilFoto(ImageSource.camera);
                },
              ),

              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.chipGreenBg,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.photo_library_outlined, color: AppColors.primary),
                ),
                title: const Text('Pilih dari Galeri'),
                subtitle: const Text('Pilih foto lahan yang sudah ada di memori HP'),
                onTap: () {
                  Navigator.pop(ctx);
                  _ambilFoto(ImageSource.gallery);
                },
              ),

              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.orange.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.image_outlined, color: Colors.orange),
                ),
                title: const Text('Gunakan Foto Contoh Lahan Padi / Jagung'),
                onTap: () {
                  Navigator.pop(ctx);
                  _pilihFotoContoh();
                },
              ),

              if (_fotoPath != null)
                ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.error.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.delete_outline, color: AppColors.error),
                  ),
                  title: const Text('Hapus Foto Terpilih', style: TextStyle(color: AppColors.error)),
                  onTap: () {
                    Navigator.pop(ctx);
                    setState(() => _fotoPath = null);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _ambilFoto(ImageSource source) async {
    try {
      final picked = await _imagePicker.pickImage(
        source: source,
        maxWidth: 1080,
        maxHeight: 1080,
        imageQuality: 78,
      );
      if (picked != null) {
        setState(() => _fotoPath = picked.path);
      }
    } catch (e) {
      if (!mounted) return;
      final isMissingPlugin = e.toString().contains('MissingPluginException');
      final errorMsg = isMissingPlugin
          ? 'Aplikasi perlu di-restart penuh: Hentikan flutter run (tekan "q" di terminal) lalu jalankan "flutter run" ulang agar plugin native kamera/galeri terdaftar.'
          : 'Tidak dapat mengambil foto: $e';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(errorMsg),
          backgroundColor: AppColors.error,
          duration: const Duration(seconds: 5),
        ),
      );
    }
  }

  void _pilihFotoContoh() {
    Widget itemFoto(BuildContext ctx, String path, String label) {
      return GestureDetector(
        onTap: () {
          setState(() => _fotoPath = path);
          Navigator.pop(ctx);
        },
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.asset(path, width: 100, height: 75, fit: BoxFit.cover),
            ),
            const SizedBox(height: 6),
            Text(label),
          ],
        ),
      );
    }

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Pilih Contoh Foto Lahan'),
        content: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            itemFoto(ctx, 'assets/images/lahan_padi.webp', 'Lahan Padi'),
            itemFoto(ctx, 'assets/images/lahan_jagung.webp', 'Lahan Jagung'),
          ],
        ),
      ),
    );
  }

  Future<void> _simpan() async {
    setState(() => _autoValidate = true);

    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    setState(() => _isLoading = true);

    final nama = _namaController.text.trim();
    final luas = double.parse(_luasController.text.trim().replaceAll(',', '.'));
    final lokasi = _lokasiController.text.trim().isEmpty
        ? 'Lokasi belum diatur'
        : _lokasiController.text.trim();

    final fotoFinal = _fotoPath;

    final lahanProvider = context.read<LahanProvider>();
    final isEdit = widget.lahanToEdit != null;
    final bool success;

    if (isEdit) {
      final updated = widget.lahanToEdit!.copyWith(
        namaLahan: nama,
        luasLahan: luas,
        lokasi: _lokasiController.text.trim().isEmpty ? null : lokasi,
        fotoUrl: fotoFinal,
      );
      success = await lahanProvider.updateLahan(updated);
    } else {
      final baru = Lahan(
        idLahan: DateTime.now().millisecondsSinceEpoch % 10000,
        namaLahan: nama,
        luasLahan: luas,
        komoditasUtama: 'Belum Ditanami',
        lokasi: lokasi,
        fotoUrl: fotoFinal,
        tanggalDibuat: DateTime.now(),
      );
      success = await lahanProvider.tambahLahan(baru);
    }

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (success) {
      var openQueue = false;
      if (lahanProvider.lastSavedOffline) {
        openQueue = await OfflineInfoDialog.showSavedOffline(
          context,
          autoOpenQueue: false,
          title: 'Data Berhasil Diinputkan',
          message: isEdit
              ? 'Perubahan lahan tersimpan di HP dan masih menunggu dikirim. Periksa statusnya di Perubahan di HP.'
              : 'Lahan tersimpan di HP dan masih menunggu dikirim. Periksa statusnya di Perubahan di HP.',
        );
      } else {
        await JadwalSuccessDialog.show(
          context,
          imagePath: 'assets/images/success_lahan.png',
          title: isEdit
              ? 'Data lahan\nberhasil diperbarui!'
              : 'Data lahan\nberhasil ditambahkan!',
          subtitle: isEdit
              ? 'Perubahan data lahan telah berhasil disimpan dan diperbarui.'
              : 'Informasi lahan telah disimpan dan siap digunakan untuk perencanaan siklus tanam Anda.',
        );
      }

      if (!mounted) return;
      final navigator = Navigator.of(context);
      navigator.pop(true);
      if (openQueue && navigator.mounted) {
        showDialog<void>(
          context: navigator.context,
          builder: (_) => const OfflineQueueDialog(),
        );
      }
    } else {
      await showDialog<void>(
        context: context,
        builder: (_) => OfflineInfoDialog(
          title: 'Belum Dapat Menyimpan Lahan',
          message: lahanProvider.errorMessage ?? 'Gagal menyimpan data lahan.',
          buttonText: 'Mengerti',
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.lahanToEdit != null;

    return Scaffold(
      backgroundColor: AppColors.homeBackground,
      appBar: AppBar(
        title: Text(
          isEdit ? 'Edit Data Lahan' : 'Tambah Lahan Baru',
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

              _buildSectionLabel('Foto Lahan'),
              const SizedBox(height: AppSpacing.p8),
              _buildPhotoUploadArea(),
              const SizedBox(height: AppSpacing.p20),

              _buildSectionLabel('Nama Lahan *'),
              const SizedBox(height: AppSpacing.p8),
              TextFormField(
                controller: _namaController,
                decoration: _inputDecoration(
                  hint: 'Contoh: Lahan Jagung Timur',
                  prefixIcon: Icons.landscape_outlined,
                ),
                textInputAction: TextInputAction.next,
                validator: (val) => Validators.minLength(
                  val,
                  3,
                  fieldName: 'Nama lahan',
                ),
              ),
              const SizedBox(height: AppSpacing.p20),

              _buildSectionLabel('Luas Lahan (Hektar) *'),
              const SizedBox(height: AppSpacing.p8),
              TextFormField(
                controller: _luasController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: _inputDecoration(
                  hint: 'Contoh: 0.5 atau 1.2',
                  prefixIcon: Icons.square_foot_outlined,
                  suffixText: 'ha',
                ),
                textInputAction: TextInputAction.next,
                validator: (val) => Validators.positiveNumber(
                  val,
                  fieldName: 'Luas lahan',
                ),
              ),
              const SizedBox(height: AppSpacing.p20),

              _buildSectionLabel('Lokasi Lahan *'),
              const SizedBox(height: AppSpacing.p8),
              TextFormField(
                controller: _lokasiController,
                decoration: _inputDecoration(
                  hint: 'Contoh: Kab. Padang Pariaman',
                  prefixIcon: Icons.place_outlined,
                ),
                textInputAction: TextInputAction.done,
                validator: (val) => Validators.minLength(
                  val,
                  3,
                  fieldName: 'Lokasi lahan',
                ),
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
                      ? const SavingIndicator()
                      : Text(
                          isEdit ? 'Simpan Perubahan' : 'Simpan Lahan',
                          style: AppTextStyles.authButton.copyWith(fontSize: 16),
                        ),
                ),
              ),
              const SizedBox(height: AppSpacing.p20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPhotoUploadArea() {
    if (_fotoPath != null) {
      return Container(
        height: 180,
        decoration: BoxDecoration(
          borderRadius: AppSpacing.roundedCard,
          border: Border.all(color: AppColors.divider),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            ClipRRect(
              borderRadius: AppSpacing.roundedCard,
              child: _buildPreviewPhoto(_fotoPath!),
            ),
            Positioned(
              bottom: 10,
              right: 10,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  FilledButton.icon(
                    onPressed: _pilihSumberFoto,
                    icon: const Icon(Icons.camera_alt, size: 16),
                    label: const Text('Ganti Foto'),
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.black.withValues(alpha: 0.7),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Material(
                    color: Colors.black.withValues(alpha: 0.7),
                    shape: const CircleBorder(),
                    child: IconButton(
                      icon: const Icon(Icons.delete_outline, size: 18, color: Colors.white),
                      onPressed: () => setState(() => _fotoPath = null),
                      tooltip: 'Hapus foto',
                      constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                      padding: EdgeInsets.zero,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: _pilihSumberFoto,
        borderRadius: AppSpacing.roundedCard,
        child: Container(
          height: 130,
          decoration: BoxDecoration(
            color: AppColors.chipGreenBg,
            borderRadius: AppSpacing.roundedCard,
            border: Border.all(
              color: AppColors.primary.withValues(alpha: 0.3),
              width: 1.5,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.add_a_photo_outlined,
                  color: AppColors.primary,
                  size: 22,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Unggah Foto Lahan',
                style: AppTextStyles.cardTitle.copyWith(
                  color: AppColors.primary,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Ambil dari Kamera atau Galeri ponsel',
                style: AppTextStyles.cardSubtitle.copyWith(fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPreviewPhoto(String path) => AppPhotoImage(
        path: path,
        fallback: Container(
          color: AppColors.chipGreenBg,
          child: const Center(
            child: Icon(Icons.image_outlined, color: AppColors.primary, size: 36),
          ),
        ),
      );

  Widget _buildSectionLabel(String text) {
    return Text(
      text,
      style: AppTextStyles.cardTitle.copyWith(fontSize: 14),
    );
  }

  OutlineInputBorder _border([Color color = AppColors.divider, double width = 1.0]) {
    return OutlineInputBorder(
      borderRadius: AppSpacing.roundedCard,
      borderSide: BorderSide(color: color, width: width),
    );
  }

  InputDecoration _inputDecoration({
    required String hint,
    required IconData prefixIcon,
    String? suffixText,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: AppTextStyles.cardSubtitle.copyWith(fontSize: 14),
      prefixIcon: Icon(prefixIcon, color: AppColors.primary, size: 20),
      suffixText: suffixText,
      suffixStyle: AppTextStyles.cardSubtitle.copyWith(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: AppColors.textSecondary,
      ),
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.p16,
        vertical: AppSpacing.p14,
      ),
      border: _border(),
      enabledBorder: _border(),
      focusedBorder: _border(AppColors.primary, 1.5),
      errorBorder: _border(AppColors.error),
      focusedErrorBorder: _border(AppColors.error, 1.5),
    );
  }
}
