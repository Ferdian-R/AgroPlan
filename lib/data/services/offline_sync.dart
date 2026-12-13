import 'dart:convert';

import 'package:agroplan/data/services/offline_outbox.dart';

/// Result of sending one durable operation. A retry must keep its operation ID.
class OfflineSendResult {
  const OfflineSendResult(this.statusCode, {this.serverId});
  final int statusCode;
  final int? serverId;
}

typedef OfflineSender = Future<OfflineSendResult> Function(
    String kind, String operationId, Map<String, dynamic> payload, String? photoPath);

class OfflineSync {
  OfflineSync({required this.outbox, required this.sender, required this.currentAccount, this.onSynced});
  final OfflineOutbox outbox;
  final OfflineSender sender;
  final String? Function() currentAccount;
  final void Function(int localId)? onSynced;
  static final Set<String> _running = {};

  /// Preserve ordering after conflicts, except for operations known to be independent.
  Future<void> sync(String account) async {
    if (account.isEmpty || currentAccount() != account || !_running.add(account)) return;
    try {
      await outbox.recoverInterrupted(account);
      final rows = await outbox.list(account);
      final conflictingKinds = <String>{};
      for (final row in rows) {
        if (currentAccount() != account) return;
        final state = row['state'] as String;
        if (state == 'synced' || state == 'archived' || state == 'removed') continue;
        if (state == 'conflict') {
          conflictingKinds.add(row['kind'] as String);
          continue;
        }
        // New land is independent. Land metadata and condition reports are
        // independent of maintenance status, but not of other conflicts.
        final kind = row['kind'] as String;
        final independent = kind == 'lahan_baru' ||
            ((kind == 'lahan_edit' || kind == 'laporan') &&
                conflictingKinds.every((k) => k == 'jadwal'));
        if (conflictingKinds.isNotEmpty && !independent) continue;
        final id = row['local_id'] as int;
        await outbox.setState(account, id, 'sending');
        if (currentAccount() != account) {
          await outbox.setState(account, id, 'pending');
          return;
        }
        try {
          final result = await sender(row['kind'] as String, row['operation_id'] as String,
              Map<String, dynamic>.from(jsonDecode(row['payload'] as String) as Map), row['photo_path'] as String?);
          if (result.statusCode >= 200 && result.statusCode < 300) {
            await outbox.setState(account, id, 'synced', serverId: result.serverId);
            onSynced?.call(id);
          } else if (result.statusCode == 409 || result.statusCode == 404) {
            await outbox.setState(account, id, 'conflict', error: 'Data di server berubah atau tidak tersedia.');
            conflictingKinds.add(row['kind'] as String);
          } else {
            await outbox.setState(account, id, 'failed', error: result.statusCode == 401 || result.statusCode == 403
                ? 'Sesi berakhir. Masuk kembali untuk mengirim.' : 'Belum dapat mengirim. Coba lagi.');
            return;
          }
        } catch (_) {
          await outbox.setState(account, id, 'failed', error: 'Belum dapat mengirim. Periksa koneksi dan coba lagi.');
          return;
        }
      }
    } finally {
      _running.remove(account);
    }
  }
}
