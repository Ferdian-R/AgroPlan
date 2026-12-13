import 'package:flutter/material.dart';
import 'package:agroplan/domain/models/siklus_tanam.dart';
import 'package:agroplan/ui/core/theme/app_colors.dart';

/// Penjelasan yang sama digunakan pada beranda dan halaman perawatan.
void tampilkanPenjelasanHst(BuildContext context) {
  showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Dasar jadwal perawatan'),
      content: const Text(
        'HST berarti Hari Setelah Tanam. Tanggal tanam yang dicatat adalah 0 HST; '
        'hari berikutnya 1 HST.\n\n'
        'Jadwal otomatis dibuat dari tanggal tanam dan acuan perawatan untuk jenis tanaman. '
        'Contohnya, kegiatan 10 HST dijadwalkan 10 hari setelah tanggal tanam. '
        'Jadwal yang dibuat sendiri mengikuti tanggal pilihan Anda. '
        'Jika kegiatan ditunda, tanggal pelaksanaannya mengikuti tanggal penundaan.',
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Mengerti'))],
    ),
  );
}

class RingkasanUmurTanaman extends StatelessWidget {
  const RingkasanUmurTanaman({super.key, required this.siklus, required this.onJadwal, required this.onLapor});

  final SiklusTanam siklus;
  final VoidCallback onJadwal;
  final VoidCallback onLapor;

  @override
  Widget build(BuildContext context) {
    final umur = siklus.isRencanaTanamMendatang
        ? 'Rencana tanam ${siklus.hariMenujuTanam} hari lagi'
        : '${siklus.hst} HST';
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(siklus.komoditas, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          Text(siklus.namaLahan, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: AppColors.textSecondary)),
          const SizedBox(height: 10),
          Text(umur, style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.primary)),
          Text('Tanggal tanam: ${siklus.formattedTanggalTanam}',
              style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
          const Spacer(),
          Row(children: [
            Expanded(child: OutlinedButton(onPressed: onJadwal, child: const Text('Jadwal'))),
            const SizedBox(width: 8),
            Expanded(child: FilledButton(onPressed: onLapor, child: const Text('Lapor'))),
          ]),
        ],
      ),
    );
  }
}
