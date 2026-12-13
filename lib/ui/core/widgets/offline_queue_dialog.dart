import 'package:agroplan/data/services/offline_manager.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'dart:convert';

class OfflineQueueDialog extends StatelessWidget {
  const OfflineQueueDialog({super.key});

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Perubahan di HP'),
    content: SizedBox(width: 360, child: Consumer<OfflineManager>(builder: (context, manager, _) {
      final rows = manager.rows.where((r) => r['state'] != 'synced').toList();
      if (rows.isEmpty) return const Text('Tidak ada perubahan yang menunggu.');
      return ListView(shrinkWrap: true, children: rows.map((row) {
        final state = row['state'] as String;
        final id = row['local_id'] as int;
        Map payload = {};
        try { payload = jsonDecode(row['payload'] as String) as Map; } catch (_) {}
        final detail = row['kind'] == 'laporan'
            ? '${payload['nama_lahan'] ?? 'Lahan'} • ${payload['jenis_kondisi'] ?? 'Laporan'}'
            : 'Jadwal #${payload['id_jadwal'] ?? '-'}';
        final label = switch (state) {
          'pending' => 'Menunggu dikirim', 'sending' => 'Sedang mengirim',
          'failed' => 'Gagal dikirim', 'conflict' => 'Perlu perhatian: data server berubah',
          'archived' => 'Disimpan di HP, tidak dikirim', _ => state,
        };
        return ListTile(
          title: Text(row['kind'] == 'laporan' ? 'Laporan kondisi' : 'Status perawatan'),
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
