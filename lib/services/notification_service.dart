import 'dart:ui' show Color;

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import 'api_service.dart';

class NotificationService {
  static const int _dailyReminderId = 1001;
  static const String _prefKey = 'notif_daily_enabled';
  static const String _channelId = 'daily_reminder';
  static const String _channelName = 'Pengingat Harian';
  static const String _channelDesc =
      'Notifikasi pengingat catat transaksi harian jam 12.00';

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  // ─── Init ────────────────────────────────────────────────────────────────
  static Future<void> init() async {
    tz.initializeTimeZones();

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosInit = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    await _plugin.initialize(
      const InitializationSettings(android: androidInit, iOS: iosInit),
      onDidReceiveNotificationResponse: _onNotificationTap,
    );

    // Buat notification channel (Android 8+)
    await _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(
          const AndroidNotificationChannel(
            _channelId,
            _channelName,
            description: _channelDesc,
            importance: Importance.high,
            playSound: true,
            enableVibration: true,
          ),
        );
  }

  static void _onNotificationTap(NotificationResponse response) {
    // Bisa navigate ke add_transaction jika diperlukan
  }

  // ─── Permission check ────────────────────────────────────────────────────
  static Future<bool> isPermissionGranted() async {
    final android = _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    if (android != null) {
      final granted = await android.areNotificationsEnabled();
      return granted ?? false;
    }
    return false;
  }

  // ─── Enable / Disable daily reminder ────────────────────────────────────
  static Future<void> setDailyReminderEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefKey, enabled);
    if (enabled) {
      await _scheduleDailyReminder();
    } else {
      await cancelDailyReminder();
    }
  }

  static Future<bool> isDailyReminderEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_prefKey) ?? true; // default aktif
  }

  // ─── Schedule jam 12.00 tiap hari ────────────────────────────────────────
  static Future<void> _scheduleDailyReminder() async {
    await _plugin.cancel(_dailyReminderId);

    final tz.TZDateTime now = tz.TZDateTime.now(tz.local);
    tz.TZDateTime scheduledDate = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      12, // jam 12.00 siang
      0,
      0,
    );

    // Jika sudah lewat jam 12 hari ini, schedule untuk besok
    if (scheduledDate.isBefore(now)) {
      scheduledDate = scheduledDate.add(const Duration(days: 1));
    }

    await _plugin.zonedSchedule(
      _dailyReminderId,
      'Hei, jangan lupa catat! 📒',
      'Kamu belum mencatat transaksi hari ini. Yuk catat sekarang!',
      scheduledDate,
      NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          _channelName,
          channelDescription: _channelDesc,
          importance: Importance.high,
          priority: Priority.high,
          icon: '@mipmap/ic_launcher',
          color: const Color(0xFF7417F6),
          styleInformation: const BigTextStyleInformation(
            'Kamu belum mencatat transaksi hari ini. Yuk catat sekarang!',
            summaryText: 'FinChat',
          ),
        ),
        iOS: const DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.time, // repeat harian
    );
  }

  static Future<void> cancelDailyReminder() async {
    await _plugin.cancel(_dailyReminderId);
  }

  // ─── Cek saat app dibuka: batalkan notif jika sudah ada transaksi hari ini
  static Future<void> checkAndReschedule() async {
    final enabled = await isDailyReminderEnabled();
    if (!enabled) return;

    final hasPermission = await isPermissionGranted();
    if (!hasPermission) return;

    final token = ApiService.token;
    if (token == null || token.isEmpty) return;

    try {
      final hasTransaction = await ApiService.hasTransactionToday();
      if (hasTransaction) {
        // Sudah catat hari ini → cancel notif hari ini, schedule besok
        await cancelDailyReminder();
        await _scheduleForTomorrow();
      } else {
        // Belum catat → pastikan notif jam 12 terjadwal
        await _scheduleDailyReminder();
      }
    } catch (_) {
      // Jika API offline, tetap jaga jadwal
      await _scheduleDailyReminder();
    }
  }

  static Future<void> _scheduleForTomorrow() async {
    await _plugin.cancel(_dailyReminderId);

    final tz.TZDateTime now = tz.TZDateTime.now(tz.local);
    final tz.TZDateTime tomorrow = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day + 1,
      12,
      0,
      0,
    );

    await _plugin.zonedSchedule(
      _dailyReminderId,
      'Hei, jangan lupa catat! 📒',
      'Kamu belum mencatat transaksi hari ini. Yuk catat sekarang!',
      tomorrow,
      NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          _channelName,
          channelDescription: _channelDesc,
          importance: Importance.high,
          priority: Priority.high,
          icon: '@mipmap/ic_launcher',
          color: const Color(0xFF7417F6),
          styleInformation: const BigTextStyleInformation(
            'Kamu belum mencatat transaksi hari ini. Yuk catat sekarang!',
            summaryText: 'FinChat',
          ),
        ),
        iOS: const DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  // ─── Aktifkan setelah user beri izin di settings ─────────────────────────
  static Future<void> activateAfterPermission() async {
    await setDailyReminderEnabled(true);
    await checkAndReschedule();
  }
}
