import 'package:firebase_messaging/firebase_messaging.dart';

/// Tipe notifikasi push AgroPlan yang dikirim dari backend FCM.
class PushNotificationType {
  PushNotificationType._();

  static const String planting = 'planting';
  static const String conditionReport = 'condition_report';
  static const String maintenance = 'maintenance';

  static const Set<String> validTypes = {
    planting,
    conditionReport,
    maintenance,
  };
}

/// Model terstruktur untuk pesan push notification FCM AgroPlan
/// (kombinasi notification message + data message).
class PushNotificationMessage {
  final String? messageId;
  final String type;
  final String title;
  final String body;
  final int? idPengguna;
  final int? idLahan;
  final int? idSiklus;
  final int? idJadwal;
  final String? tanggalTarget;
  final DateTime receivedAt;
  final String? statusPengiriman;

  const PushNotificationMessage({
    this.messageId,
    required this.type,
    required this.title,
    required this.body,
    this.idPengguna,
    this.idLahan,
    this.idSiklus,
    this.idJadwal,
    this.tanggalTarget,
    required this.receivedAt,
    this.statusPengiriman,
  });

  bool get isValidType => PushNotificationType.validTypes.contains(type);

  /// Kunci unik untuk mencegah tampilan atau navigasi ganda pada pesan yang sama.
  String get dedupSignature {
    if (messageId != null && messageId!.isNotEmpty) {
      return 'mid:$messageId';
    }
    return '$type:${idLahan ?? ''}:${idSiklus ?? ''}:${idJadwal ?? ''}:${tanggalTarget ?? ''}:$title';
  }

  static int? _parseInt(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    final str = value.toString().trim();
    if (str.isEmpty) return null;
    return int.tryParse(str);
  }

  factory PushNotificationMessage.fromRemoteMessage(RemoteMessage message) {
    final data = message.data;
    final rawType = (data['type'] ?? '').toString().trim();
    final title = message.notification?.title ??
        (data['title']?.toString().trim().isNotEmpty == true
            ? data['title'].toString().trim()
            : 'Notifikasi AgroPlan');
    final body = message.notification?.body ??
        (data['body']?.toString().trim().isNotEmpty == true
            ? data['body'].toString().trim()
            : 'Anda memiliki pembaruan baru pada lahan Anda.');

    return PushNotificationMessage(
      messageId: message.messageId,
      type: rawType,
      title: title,
      body: body,
      idPengguna: _parseInt(data['id_pengguna']),
      idLahan: _parseInt(data['id_lahan']),
      idSiklus: _parseInt(data['id_siklus']),
      idJadwal: _parseInt(data['id_jadwal']),
      tanggalTarget: data['tanggal_target']?.toString(),
      receivedAt: message.sentTime ?? DateTime.now(),
    );
  }

  factory PushNotificationMessage.fromBackendJson(Map<String, dynamic> json) {
    return PushNotificationMessage(
      messageId: json['fcm_message_id']?.toString() ??
          json['id_notifikasi']?.toString(),
      type: (json['tipe_notifikasi'] ?? json['type'] ?? '').toString().trim(),
      title: (json['judul'] ?? 'Notifikasi AgroPlan').toString(),
      body: (json['isi'] ?? '').toString(),
      idPengguna: _parseInt(json['id_pengguna']),
      idLahan: _parseInt(json['id_lahan']),
      idSiklus: _parseInt(json['id_siklus']),
      idJadwal: _parseInt(json['id_jadwal']),
      tanggalTarget: json['tanggal_target']?.toString(),
      receivedAt: json['tanggal_dibuat'] != null
          ? DateTime.tryParse(json['tanggal_dibuat'].toString()) ??
              DateTime.now()
          : DateTime.now(),
      statusPengiriman: json['status_pengiriman']?.toString(),
    );
  }
}
