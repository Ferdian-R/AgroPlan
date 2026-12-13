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
  OfflineSync({required this.outbox, required this.sender, required this.currentAccount});
  final OfflineOutbox outbox;
  final OfflineSender sender;
  final String? Function() currentAccount;
  static final Set<String> _running = {};

  /// Process in order. A failure blocks later operations to preserve ordering.
  Future<void> sync(String account) async {
    if (account.isEmpty || currentAccount() != account || !_running.add(account)) return;
    try {
      await outbox.recoverInterrupted(account);
      final rows = await outbox.list(account);
      for (final row in rows) {
        if (currentAccount() != account) return;
        final state = row['state'] as String;
        if (state == 'synced' || state == 'archived') continue;
        if (state == 'conflict') return;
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
          } else if (result.statusCode == 409 || result.statusCode == 404) {
            await outbox.setState(account, id, 'conflict', error: 'Data di server berubah atau tidak tersedia.');
            return;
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
