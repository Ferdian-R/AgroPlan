import 'package:flutter/material.dart';
import 'package:agroplan/ui/lahan/view_models/lahan_provider.dart';
import 'package:provider/provider.dart';

class LahanCacheBanner extends StatelessWidget {
  const LahanCacheBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<LahanProvider>();
    if (!provider.usingCache) return const SizedBox.shrink();
    return Material(
      color: const Color(0xfffff4d7),
      child: ListTile(
        dense: true,
        leading: const Icon(Icons.cloud_off_outlined),
        title: Text(provider.isLoading
            ? 'Menampilkan data tersimpan; memperbarui dari server.'
            : 'Data tersimpan mungkin belum terbaru.'),
        trailing: provider.isLoading ? null : TextButton(
          onPressed: provider.loadDaftarLahan,
          child: const Text('Muat ulang'),
        ),
      ),
    );
  }
}
