import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import 'package:agroplan/domain/models/siklus_tanam.dart';

/// Metadata pengingat tanam yang tersimpan untuk pelacakan status di UI & pengujian (FR-06).
class PengingatTanamInfo {
  final int idSiklus;
  final String komoditas;
  final String namaLahan;
  final DateTime tanggalRencanaTanam;
  final DateTime? jadwalNotifikasiHariH;
  final DateTime? jadwalNotifikasiHMin1;
  final bool sudahDikirimHariIni;

  const PengingatTanamInfo({
    required this.idSiklus,
    required this.komoditas,
    required this.namaLahan,
    required this.tanggalRencanaTanam,
    this.jadwalNotifikasiHariH,
    this.jadwalNotifikasiHMin1,
    this.sudahDikirimHariIni = false,
  });
}

/// Layanan Notifikasi Lokal (Modul 1: FR-06 & Modul 3: FR-19).
/// Mengirim notifikasi instan dan terjadwal ke status bar / control panel perangkat pengguna.
class NotificationService {
  NotificationService._();

  static final FlutterLocalNotificationsPlugin _notificationsPlugin =
      FlutterLocalNotificationsPlugin();

  static bool _isInitialized = false;
  static bool _tzInitialized = false;

  /// Navigator key opsional agar tap notifikasi dapat membuka halaman terkait.
  static GlobalKey<NavigatorState>? navigatorKey;

  /// Daftar pengingat rencana tanam aktif yang tercatat di sesi ini (FR-06).
  static final Map<int, PengingatTanamInfo> _pengingatTanamAktif = {};

  /// Menjaga agar notifikasi langsung hari-H tidak dikirim berulang kali saat sinkronisasi.
  static final Set<int> _notifikasiHariIniTerkirim = {};

  /// Channel ID khusus pengingat rencana tanam (FR-06)
  static const String _channelTanamId = 'agroplan_tanam_channel';
  static const String _channelTanamName = 'Pengingat Rencana Tanam';
  static const String _channelTanamDesc =
      'Notifikasi pengingat pada tanggal rencana tanam siklus tanam AgroPlan';

  /// Channel ID untuk pengingat jadwal perawatan (FR-19)
  static const String _channelPerawatanId = 'agroplan_reminders_channel';
  static const String _channelPerawatanName = 'Pengingat AgroPlan';
  static const String _channelPerawatanDesc =
      'Saluran pengingat jadwal perawatan dan rencana tanam AgroPlan';

  /// ID unik notifikasi Hari-H (200000..299999) dan H-1 (300000..399999) per siklus
  static int idNotifikasiTanamHariH(int idSiklus) =>
      200000 + (idSiklus.abs() % 100000);

  static int idNotifikasiTanamHMin1(int idSiklus) =>
      300000 + (idSiklus.abs() % 100000);

  /// Daftar pengingat rencana tanam yang sedang aktif/terjadwal
  static Map<int, PengingatTanamInfo> get pengingatTanamAktif =>
      Map.unmodifiable(_pengingatTanamAktif);

  /// Cek apakah suatu siklus memiliki jadwal pengingat tanam aktif
  static PengingatTanamInfo? getInfoPengingat(int idSiklus) =>
      _pengingatTanamAktif[idSiklus];

  /// Reset state in-memory (khusus untuk kebutuhan unit test)
  @visibleForTesting
  static void resetStateForTesting() {
    _pengingatTanamAktif.clear();
    _notifikasiHariIniTerkirim.clear();
  }

  /// Inisialisasi zona waktu lokal (WIB/WITA/WIT sesuai offset perangkat)
  static void _ensureTimezoneInitialized() {
    if (_tzInitialized) return;
    try {
      tz.initializeTimeZones();
      final offsetHours = DateTime.now().timeZoneOffset.inHours;
      String locationName = 'Asia/Jakarta';
      if (offsetHours == 8) {
        locationName = 'Asia/Makassar';
      } else if (offsetHours == 9) {
        locationName = 'Asia/Jayapura';
      }
      tz.setLocalLocation(tz.getLocation(locationName));
      _tzInitialized = true;
    } catch (e) {
      debugPrint('Error initializing timezone: $e');
    }
  }

  /// Inisialisasi plugin notifikasi lokal & izin Android
  static Future<void> init() async {
    _ensureTimezoneInitialized();
    if (_isInitialized) return;

    try {
      // Web dan desktop non-Android tidak memerlukan konfigurasi AndroidInitializationSettings
      if (kIsWeb) {
        _isInitialized = true;
        return;
      }
      if (defaultTargetPlatform != TargetPlatform.android) {
        _isInitialized = true;
        return;
      }

      const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');

      const initSettings = InitializationSettings(
        android: androidSettings,
      );

      await _notificationsPlugin.initialize(
        settings: initSettings,
        onDidReceiveNotificationResponse: _handleNotificationResponse,
      );

      final androidImplementation = _notificationsPlugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();

      if (androidImplementation != null) {
        // Izin notifikasi Android 13+ (API 33+)
        await androidImplementation.requestNotificationsPermission();

        // Izin exact alarm Android 12+ agar pengingat rencana tanam tepat waktu
        final canExact =
            await androidImplementation.canScheduleExactNotifications() ?? false;
        if (!canExact) {
          await androidImplementation.requestExactAlarmsPermission();
        }
      }

      _isInitialized = true;
    } catch (e) {
      debugPrint('Error initializing notification service: $e');
    }
  }

  static void _handleNotificationResponse(NotificationResponse details) {
    final payload = details.payload;
    debugPrint('Notification clicked with payload: $payload');
    if (payload == null || payload.isEmpty) return;

    final nav = navigatorKey?.currentState;
    if (nav != null) {
      nav.pushNamed(payload);
    }
  }

  static Future<AndroidScheduleMode> _resolveAndroidScheduleMode() async {
    try {
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        final androidImpl = _notificationsPlugin
            .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin>();
        final canExact = await androidImpl?.canScheduleExactNotifications() ?? false;
        if (canExact) {
          return AndroidScheduleMode.exactAllowWhileIdle;
        }
      }
    } catch (_) {}
    return AndroidScheduleMode.inexactAllowWhileIdle;
  }

  /// Menampilkan notifikasi instan pada status bar / notification drawer pengguna
  static Future<void> showNotification({
    required int id,
    required String title,
    required String body,
    String? payload,
    bool isTanamChannel = false,
  }) async {
    try {
      if (!_isInitialized) {
        await init();
      }

      if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
        debugPrint('[Notifikasi Lokal] $title - $body');
        return;
      }

      final androidDetails = isTanamChannel
          ? AndroidNotificationDetails(
              _channelTanamId,
              _channelTanamName,
              channelDescription: _channelTanamDesc,
              importance: Importance.max,
              priority: Priority.high,
              showWhen: true,
              icon: '@mipmap/ic_launcher',
              enableVibration: true,
              styleInformation: BigTextStyleInformation(body),
            )
          : const AndroidNotificationDetails(
              _channelPerawatanId,
              _channelPerawatanName,
              channelDescription: _channelPerawatanDesc,
              importance: Importance.high,
              priority: Priority.high,
              showWhen: true,
              icon: '@mipmap/ic_launcher',
              enableVibration: true,
            );

      final notificationDetails = NotificationDetails(
        android: androidDetails,
      );

      await _notificationsPlugin.show(
        id: id,
        title: title,
        body: body,
        notificationDetails: notificationDetails,
        payload: payload,
      );
    } catch (e) {
      debugPrint('Error showing notification: $e');
    }
  }

  /// FR-19: Kirim notifikasi pengingat jadwal perawatan jatuh tempo
  static Future<void> kirimNotifikasiJadwalJatuhTempo({
    required int idJadwal,
    required String namaKegiatan,
    required String namaLahan,
  }) async {
    await showNotification(
      id: idJadwal + 1000,
      title: '🌾 Pengingat Perawatan: $namaKegiatan',
      body:
          'Jadwal $namaKegiatan di $namaLahan telah jatuh tempo hari ini. Segera laksanakan!',
      payload: '/jadwal-perawatan',
    );
  }

  /// FR-06: Kirim notifikasi instan pengingat rencana tanam
  static Future<void> kirimNotifikasiRencanaTanam({
    required int idSiklus,
    required String komoditas,
    required String namaLahan,
    String? tanggalFormatted,
  }) async {
    final tglInfo = tanggalFormatted != null ? ' ($tanggalFormatted)' : '';
    await showNotification(
      id: idNotifikasiTanamHariH(idSiklus),
      title: '🌱 Pengingat Tanam: $komoditas',
      body:
          'Hari ini$tglInfo adalah tanggal rencana tanam $komoditas di $namaLahan. Segera lakukan penanaman!',
      payload: '/daftar-siklus',
      isTanamChannel: true,
    );
  }

  /// FR-06: Menjadwalkan notifikasi pengingat otomatis pada tanggal rencana tanam siklus terkait.
  ///
  /// Aturan penjadwalan:
  /// - Jika siklus berstatus 'Selesai', semua pengingat terkait dibatalkan.
  /// - Jika tanggal rencana tanam di masa depan (> hari ini):
  ///   1. Menjadwalkan pengingat Hari-H pada pukul 07:00 waktu lokal.
  ///   2. Menjadwalkan pengingat H-1 pada pukul 19:00 waktu lokal (jika masih di masa depan).
  /// - Jika tanggal rencana tanam tepat pada hari ini:
  ///   - Sebelum pukul 07:00 → dijadwalkan pukul 07:00 hari ini.
  ///   - Pukul 07:00 atau lewat → langsung dikirim saat itu juga (maks. 1x per sesi per siklus).
  /// - Jika tanggal rencana tanam sudah lewat (< hari ini), tidak dijadwalkan.
  static Future<void> jadwalkanPengingatTanam({
    required SiklusTanam siklus,
    bool kirimLangsungJikaHariIni = true,
  }) async {
    _ensureTimezoneInitialized();

    if (!siklus.isBerjalan) {
      await batalkanPengingatTanam(siklus.idSiklus);
      return;
    }

    // Bersihkan jadwal lama untuk siklus ini terlebih dahulu (mendukung ubah tanggal tanam)
    await _cancelPlatformNotificationsOnly(siklus.idSiklus);

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final tglRencana = siklus.tanggalTanamDateOnly;

    // Tanggal tanam sudah berlalu sebelum hari ini
    if (tglRencana.isBefore(today)) {
      _pengingatTanamAktif.remove(siklus.idSiklus);
      return;
    }

    final targetHariH = DateTime(
      tglRencana.year,
      tglRencana.month,
      tglRencana.day,
      7,
      0,
    );

    // Kasus 1: Tanggal rencana tanam tepat HARI INI
    if (tglRencana == today) {
      if (now.isBefore(targetHariH)) {
        await _scheduleZoned(
          id: idNotifikasiTanamHariH(siklus.idSiklus),
          title: '🌱 Waktunya Tanam: ${siklus.komoditas}',
          body:
              'Hari ini (${siklus.formattedTanggalTanam}) adalah tanggal rencana tanam ${siklus.komoditas} di ${siklus.namaLahan}.',
          scheduledTime: targetHariH,
          payload: '/daftar-siklus',
        );
        _pengingatTanamAktif[siklus.idSiklus] = PengingatTanamInfo(
          idSiklus: siklus.idSiklus,
          komoditas: siklus.komoditas,
          namaLahan: siklus.namaLahan,
          tanggalRencanaTanam: tglRencana,
          jadwalNotifikasiHariH: targetHariH,
          sudahDikirimHariIni: false,
        );
      } else {
        if (kirimLangsungJikaHariIni &&
            !_notifikasiHariIniTerkirim.contains(siklus.idSiklus)) {
          _notifikasiHariIniTerkirim.add(siklus.idSiklus);
          await kirimNotifikasiRencanaTanam(
            idSiklus: siklus.idSiklus,
            komoditas: siklus.komoditas,
            namaLahan: siklus.namaLahan,
            tanggalFormatted: siklus.formattedTanggalTanam,
          );
        }
        _pengingatTanamAktif[siklus.idSiklus] = PengingatTanamInfo(
          idSiklus: siklus.idSiklus,
          komoditas: siklus.komoditas,
          namaLahan: siklus.namaLahan,
          tanggalRencanaTanam: tglRencana,
          jadwalNotifikasiHariH: now,
          sudahDikirimHariIni: _notifikasiHariIniTerkirim.contains(siklus.idSiklus),
        );
      }
      return;
    }

    // Kasus 2: Tanggal rencana tanam di MASA DEPAN
    DateTime? jadwalHMin1;
    final hMin1Date = tglRencana.subtract(const Duration(days: 1));
    final targetHMin1 = DateTime(
      hMin1Date.year,
      hMin1Date.month,
      hMin1Date.day,
      19,
      0,
    );

    if (targetHMin1.isAfter(now)) {
      jadwalHMin1 = targetHMin1;
      await _scheduleZoned(
        id: idNotifikasiTanamHMin1(siklus.idSiklus),
        title: '📋 Persiapan Tanam Besok: ${siklus.komoditas}',
        body:
            'Besok (${siklus.formattedTanggalTanam}) adalah rencana tanam ${siklus.komoditas} di ${siklus.namaLahan}. Siapkan bibit & lahan!',
        scheduledTime: targetHMin1,
        payload: '/daftar-siklus',
      );
    }

    await _scheduleZoned(
      id: idNotifikasiTanamHariH(siklus.idSiklus),
      title: '🌱 Waktunya Tanam: ${siklus.komoditas}',
      body:
          'Hari ini (${siklus.formattedTanggalTanam}) adalah tanggal rencana tanam ${siklus.komoditas} di ${siklus.namaLahan}. Selamat menanam!',
      scheduledTime: targetHariH,
      payload: '/daftar-siklus',
    );

    _pengingatTanamAktif[siklus.idSiklus] = PengingatTanamInfo(
      idSiklus: siklus.idSiklus,
      komoditas: siklus.komoditas,
      namaLahan: siklus.namaLahan,
      tanggalRencanaTanam: tglRencana,
      jadwalNotifikasiHariH: targetHariH,
      jadwalNotifikasiHMin1: jadwalHMin1,
      sudahDikirimHariIni: false,
    );
  }

  static Future<void> _scheduleZoned({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledTime,
    required String payload,
  }) async {
    try {
      if (!_isInitialized) {
        await init();
      }

      if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
        return;
      }

      final tzScheduled = tz.TZDateTime.from(scheduledTime, tz.local);
      final scheduleMode = await _resolveAndroidScheduleMode();

      final androidDetails = AndroidNotificationDetails(
        _channelTanamId,
        _channelTanamName,
        channelDescription: _channelTanamDesc,
        importance: Importance.max,
        priority: Priority.high,
        showWhen: true,
        icon: '@mipmap/ic_launcher',
        enableVibration: true,
        styleInformation: BigTextStyleInformation(body),
      );

      await _notificationsPlugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: tzScheduled,
        notificationDetails: NotificationDetails(android: androidDetails),
        androidScheduleMode: scheduleMode,
        payload: payload,
      );
    } catch (e) {
      debugPrint('Error scheduling notification ($id): $e');
    }
  }

  static Future<void> _cancelPlatformNotificationsOnly(int idSiklus) async {
    try {
      if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
      if (!_isInitialized) return;
      await _notificationsPlugin.cancel(id: idNotifikasiTanamHariH(idSiklus));
      await _notificationsPlugin.cancel(id: idNotifikasiTanamHMin1(idSiklus));
    } catch (e) {
      debugPrint('Error canceling notification for siklus $idSiklus: $e');
    }
  }

  /// FR-06: Batalkan notifikasi pengingat rencana tanam untuk siklus tertentu
  /// (dipanggil saat siklus diselesaikan atau dihapus).
  static Future<void> batalkanPengingatTanam(int idSiklus) async {
    _pengingatTanamAktif.remove(idSiklus);
    _notifikasiHariIniTerkirim.remove(idSiklus);
    await _cancelPlatformNotificationsOnly(idSiklus);
  }

  /// FR-06: Sinkronkan seluruh daftar siklus tanam dengan pengingat notifikasi lokal.
  static Future<void> sinkronkanPengingatSiklus(
    List<SiklusTanam> daftarSiklus, {
    bool kirimLangsungJikaHariIni = true,
  }) async {
    final activeIds = <int>{};
    for (final siklus in daftarSiklus) {
      if (siklus.isBerjalan) {
        activeIds.add(siklus.idSiklus);
        await jadwalkanPengingatTanam(
          siklus: siklus,
          kirimLangsungJikaHariIni: kirimLangsungJikaHariIni,
        );
      } else {
        await batalkanPengingatTanam(siklus.idSiklus);
      }
    }

    // Hapus pengingat yang siklusnya sudah tidak ada lagi di daftar
    final staleIds =
        _pengingatTanamAktif.keys.where((id) => !activeIds.contains(id)).toList();
    for (final id in staleIds) {
      await batalkanPengingatTanam(id);
    }
  }

  /// Mengambil daftar pending notification requests dari OS (khusus Android/native)
  static Future<List<PendingNotificationRequest>> getPendingNotifications() async {
    try {
      if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
        return const [];
      }
      if (!_isInitialized) {
        await init();
      }
      return await _notificationsPlugin.pendingNotificationRequests();
    } catch (e) {
      debugPrint('Error getting pending notifications: $e');
      return const [];
    }
  }
}
