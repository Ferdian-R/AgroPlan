import 'package:agroplan/data/services/offline_manager.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'dart:convert';

class OfflineQueueDialog extends StatelessWidget {
  const OfflineQueueDialog({super.key});

  /// Mengubah kode status sinkronisasi lokal menjadi label yang mudah dipahami pengguna.
  static String? statusLabel(
    String? state, {
    String conflictMessage = 'Perlu perhatian: data server berubah',
  }) =>
      switch (state) {
        'pending' => 'Menunggu dikirim',
        'sending' => 'Sedang mengirim',
        'failed' => 'Belum terkirim — tersimpan di HP',
        'conflict' => conflictMessage,
        'synced' => 'Berhasil dikirim',
        'archived' => 'Disimpan di HP, tidak dikirim',
        _ => state,
      };

  static String _titleForKind(String kind) => switch (kind) {
    'laporan' => 'Laporan kondisi',
    'jadwal' => 'Status perawatan',
    'lahan_edit' => 'Ubah data lahan',
    'lahan_baru' => 'Tambah lahan baru',
    'siklus_baru' => 'Siklus tanam baru',
    'panen_baru' => 'Catatan hasil panen',
    _ => 'Perubahan lokal',
  };

  static String _detailForRow(String kind, Map<dynamic, dynamic> payload) {
    switch (kind) {
      case 'laporan':
        return '${payload['nama_lahan'] ?? 'Lahan'} • ${payload['jenis_kondisi'] ?? 'Laporan'}';
      case 'jadwal':
        return 'Jadwal #${payload['id_jadwal'] ?? '-'}';
      case 'lahan_edit':
        final perubahan = payload['perubahan'];
        final nama = perubahan is Map ? perubahan['nama_lahan'] : null;
        return '${nama ?? payload['nama_lahan'] ?? 'Lahan #${payload['id_lahan'] ?? '-'}'}';
      case 'lahan_baru':
        return '${payload['nama_lahan'] ?? 'Lahan baru'} • ${payload['luas_lahan'] ?? '-'} ha';
      case 'siklus_baru':
        return '${payload['nama_lahan'] ?? 'Lahan'} • ${payload['komoditas'] ?? 'Komoditas'}';
      case 'panen_baru':
        return '${payload['nama_lahan'] ?? 'Lahan'} • ${payload['jumlah_hasil_ton'] ?? '-'} ton';
      default:
        return kind;
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Perubahan di HP'),
    content: SizedBox(width: 360, child: Consumer<OfflineManager>(builder: (context, manager, _) {
      final rows = manager.rows.where((r) => r['state'] != 'synced' && r['state'] != 'removed').toList();
      if (rows.isEmpty) return const Text('Tidak ada perubahan yang menunggu.');
      return ListView(shrinkWrap: true, children: rows.map((row) {
        final kind = row['kind'] as String? ?? '';
        final state = row['state'] as String;
        final id = row['local_id'] as int;
        Map payload = {};
        try { payload = jsonDecode(row['payload'] as String) as Map; } catch (_) {}
        final detail = _detailForRow(kind, payload);
        final label = statusLabel(state) ?? state;
        return ListTile(
          title: Text(_titleForKind(kind)),
          subtitle: Text('$detail\n$label${row['error'] == null ? '' : '\n${row['error']}'}'),
          isThreeLine: true,
          trailing: (state == 'conflict' || state == 'failed' || state == 'archived')
            ? PopupMenuButton<String>(onSelected: (choice) async {
                if (choice == 'retry') { await manager.setQueueState(id, 'pending'); return; }
                final confirmed = await showDialog<bool>(context: context, builder: (dialog) => AlertDialog(
                  title: const Text('Hentikan pengiriman?'),
                  content: const Text('Perubahan tidak akan dikirim. Data dan foto tetap tersimpan di HP; Anda dapat mencoba mengirimnya lagi nanti.'),
                  actions: [TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('Batal')),
                    FilledButton(onPressed: () => Navigator.pop(dialog, true), child: const Text('Hentikan'))],
                ));
                if (confirmed == true) await manager.setQueueState(id, 'archived');
              }, itemBuilder: (_) => [
                const PopupMenuItem(value: 'retry', child: Text('Coba kirim lagi')),
                if (state != 'archived') const PopupMenuItem(value: 'archive', child: Text('Hentikan pengiriman')),
              ]) : null,
        );
      }).toList());
    })),
    actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Tutup'))],
  );
}
