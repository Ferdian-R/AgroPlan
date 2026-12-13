import 'dart:convert';

/// Kumpulan fungsi validasi yang bisa dipakai ulang (reusable).
/// Aturan validator di Flutter:
/// - return null -> input VALID
/// - return 'pesan' -> input TIDAK VALID, pesan tampil di bawah field
class Validators {
  Validators._();

  static String? newPassword(String? value) {
    if (value == null || value.isEmpty) return 'Kata sandi wajib diisi';
    if (value.length < 8 || utf8.encode(value).length > 72) {
      return 'Gunakan minimal 8 karakter dan maksimal 72 byte';
    }
    if (!RegExp(r'[a-z]').hasMatch(value) || !RegExp(r'[A-Z]').hasMatch(value) ||
        !RegExp(r'[0-9]').hasMatch(value) || !RegExp(r'[^A-Za-z0-9\s]').hasMatch(value)) {
      return 'Gunakan huruf kecil, huruf besar, angka, dan simbol';
    }
    return null;
  }

  /// Validasi field wajib diisi
  static String? requiredField(String? value, {String fieldName = 'Field ini'}) {
    if (value == null || value.trim().isEmpty) {
      return '$fieldName wajib diisi';
    }
    return null;
  }

  /// Validasi panjang minimum
  static String? minLength(
    String? value,
    int min, {
    String fieldName = 'Field ini',
  }) {
    final requiredError = requiredField(value, fieldName: fieldName);
    if (requiredError != null) return requiredError;

    if (value!.trim().length < min) {
      return '$fieldName minimal $min karakter';
    }
    return null;
  }

  /// Validasi dropdown wajib dipilih (value tidak boleh null)
  static String? requiredDropdown<T>(T? value, {String fieldName = 'Pilihan ini'}) {
    if (value == null) {
      return '$fieldName wajib dipilih';
    }
    return null;
  }

  /// Validasi tanggal wajib diisi dan tidak boleh di masa lalu
  static String? futureDate(DateTime? value, {String fieldName = 'Tanggal'}) {
    if (value == null) {
      return '$fieldName wajib diisi';
    }

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final selected = DateTime(value.year, value.month, value.day);

    if (selected.isBefore(today)) {
      return '$fieldName tidak boleh di masa lalu';
    }
    return null;
  }

  /// Validasi angka desimal positif (contoh: luas lahan dalam ha)
  static String? positiveNumber(String? value, {String fieldName = 'Nilai'}) {
    final requiredError = requiredField(value, fieldName: fieldName);
    if (requiredError != null) return requiredError;

    final normalized = value!.trim().replaceAll(',', '.');
    final parsed = double.tryParse(normalized);
    if (parsed == null || parsed <= 0) {
      return '$fieldName harus berupa angka lebih dari 0';
    }
    return null;
  }
}
