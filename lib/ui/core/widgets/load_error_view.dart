import 'package:flutter/material.dart';

/// Menjelaskan kegagalan jaringan agar data tidak disalahartikan kosong.
class LoadErrorView extends StatelessWidget {
  const LoadErrorView({super.key, required this.label, required this.onRetry});

  final String label;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.cloud_off_outlined, size: 42),
        const SizedBox(height: 12),
        Text('$label belum dapat dimuat.', textAlign: TextAlign.center),
        const SizedBox(height: 8),
        const Text('Periksa koneksi dan coba lagi. Data tersimpan tidak dihapus.', textAlign: TextAlign.center),
        const SizedBox(height: 12),
        FilledButton(onPressed: onRetry, child: const Text('Coba lagi')),
      ]),
    ),
  );
}
