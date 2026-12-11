import 'dart:convert';
import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import 'api_service.dart';
import 'currency_service.dart';

enum AppNotificationType {
  budgetOver,
  budgetWarning,
  debtOverdue,
  debtUpcoming,
  dailyReminder,
}

enum AppNotificationAction {
  none,
  addTransaction,
}

class AppNotificationItem {
  final String id;
  final String title;
  final String body;
  final String timeLabel;
  final AppNotificationType type;
  final AppNotificationAction action;
  final bool isRead;

  const AppNotificationItem({
    required this.id,
    required this.title,
    required this.body,
    required this.timeLabel,
    required this.type,
    this.action = AppNotificationAction.none,
    this.isRead = false,
  });

  AppNotificationItem copyWith({
    bool? isRead,
  }) {
    return AppNotificationItem(
      id: id,
      title: title,
      body: body,
      timeLabel: timeLabel,
      type: type,
      action: action,
      isRead: isRead ?? this.isRead,
    );
  }
}

class NotificationService {
  /// ID notifikasi unik khusus pengingat transaksi harian jam 12:00
  /// (terpisah dari rentang ID anggaran 2000+ dan utang 3000+).
  static const int dailyTransactionReminderId = 1200;
  static const int dailyTransactionTestNotificationId = 1201;
  static const int _legacyDailyReminderId = 1001;

  static const String _prefKey = 'notif_daily_enabled';
  static const String _readIdsPrefKey = 'notif_read_ids';
  static const String _reminderHistoryKey = 'notif_reminder_history';
  static const String _channelId = 'daily_transaction_reminder';
  static const String _channelName = 'Pengingat Catat Harian';
  static const String _channelDesc =
      'Pengingat otomatis jam 12:00 siang jika belum mencatat transaksi hari ini';

  static const String dailyReminderTitle =
      'Jangan lupa catat transaksi hari ini';
  static const String dailyReminderBody =
      'Belum ada catatan keuangan sampai siang ini. Catat pengeluaran makan siangmu sekarang!';

  /// Status titik badge hijau pada ikon lonceng AppBar.
  static final ValueNotifier<bool> hasUnreadNotifier = ValueNotifier<bool>(false);

  static bool _tzInitialized = false;
  static bool _pluginInitialized = false;

  static const NotificationDetails _dailyReminderDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: _channelDesc,
      importance: Importance.high,
      priority: Priority.high,
      visibility: NotificationVisibility.public,
      playSound: true,
      enableVibration: true,
      icon: '@mipmap/ic_launcher',
      color: Color(0xFF4F46E5),
      styleInformation: BigTextStyleInformation(
        dailyReminderBody,
        summaryText: 'FinChat',
      ),
    ),
    iOS: DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    ),
  );

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  // ─── Init & Timezone ─────────────────────────────────────────────────────
  static void _configureLocalTimeZone() {
    if (_tzInitialized) return;
    tz.initializeTimeZones();

    final offset = DateTime.now().timeZoneOffset;
    final offsetMinutes = offset.inMinutes;
    String zoneName = 'Asia/Jakarta';

    if (offsetMinutes == 7 * 60) {
      zoneName = 'Asia/Jakarta';
    } else if (offsetMinutes == 8 * 60) {
      zoneName = 'Asia/Makassar';
    } else if (offsetMinutes == 9 * 60) {
      zoneName = 'Asia/Jayapura';
    } else {
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      for (final location in tz.timeZoneDatabase.locations.values) {
        if (location.timeZone(nowMs).offset == offset.inMilliseconds) {
          zoneName = location.name;
          break;
        }
      }
    }

    try {
      tz.setLocalLocation(tz.getLocation(zoneName));
    } catch (_) {
      tz.setLocalLocation(tz.getLocation('Asia/Jakarta'));
    }
    _tzInitialized = true;
  }

  static Future<void> init() async {
    _configureLocalTimeZone();

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosInit = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    try {
      await _plugin.initialize(
        const InitializationSettings(android: androidInit, iOS: iosInit),
        onDidReceiveNotificationResponse: _onNotificationTap,
      );
      _pluginInitialized = true;

      final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

      // Buat notification channel (Android 8+, aman diabaikan di versi lebih lama)
      await androidPlugin?.createNotificationChannel(
        const AndroidNotificationChannel(
          _channelId,
          _channelName,
          description: _channelDesc,
          importance: Importance.high,
          playSound: true,
          enableVibration: true,
        ),
      );

      // Minta izin POST_NOTIFICATIONS pada Android 13+ secara aman tanpa memblokir cold start
      if (androidPlugin != null) {
        _safeFetch<bool?>(
          androidPlugin.requestNotificationsPermission,
          null,
        );
      }
    } catch (_) {
      // Jangan crash saat inisialisasi notifikasi gagal di perangkat lawas
    }
  }

  static void _onNotificationTap(NotificationResponse response) {
    // Penanganan klik notifikasi OS (aplikasi otomatis dibuka ke halaman aktif)
  }

  // ─── Permission check ────────────────────────────────────────────────────
  static Future<bool> isPermissionGranted() async {
    try {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      if (android != null) {
        final granted = await android.areNotificationsEnabled();
        return granted ?? true;
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  // ─── Enable / Disable daily reminder ────────────────────────────────────
  static Future<void> setDailyReminderEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefKey, enabled);

    if (!enabled) {
      await cancelDailyReminder();
      await refreshUnreadBadge();
      return;
    }

    await checkAndReschedule();
    await refreshUnreadBadge();
  }

  static Future<bool> isDailyReminderEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_prefKey) ?? true; // default aktif
  }

  // ─── Penjadwalan Cerdas Pukul 12:00 Siang ────────────────────────────────
  static Future<void> _scheduleDailyReminderAt(tz.TZDateTime targetDate) async {
    _configureLocalTimeZone();
    if (!_pluginInitialized) {
      await init();
    }

    try {
      await _plugin.cancel(_legacyDailyReminderId);
      await _plugin.cancel(dailyTransactionReminderId);

      // Gunakan inexactAllowWhileIdle agar aman dari pembatasan SCHEDULE_EXACT_ALARM
      // di Android 12+ maupun perangkat MIUI/HyperOS/Xiaomi.
      await _plugin.zonedSchedule(
        dailyTransactionReminderId,
        dailyReminderTitle,
        dailyReminderBody,
        targetDate,
        _dailyReminderDetails,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    } catch (_) {
      // Jangan memblokir alur utama jika OS menolak penjadwalan
    }
  }

  /// Kirim langsung notifikasi tes ke status bar & lock screen HP untuk verifikasi/demo.
  static Future<bool> showTestDailyReminderNotification() async {
    if (!_pluginInitialized) {
      await init();
    }

    try {
      final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (androidPlugin != null) {
        final alreadyGranted =
            await androidPlugin.areNotificationsEnabled() ?? true;
        if (!alreadyGranted) {
          final requested =
              await androidPlugin.requestNotificationsPermission() ?? false;
          if (!requested) {
            return false;
          }
        }
      }

      await _plugin.show(
        dailyTransactionTestNotificationId,
        dailyReminderTitle,
        dailyReminderBody,
        _dailyReminderDetails,
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<void> cancelDailyReminder() async {
    try {
      await _plugin.cancel(_legacyDailyReminderId);
      await _plugin.cancel(dailyTransactionReminderId);
    } catch (_) {}
  }

  /// Evaluasi status transaksi hari ini untuk mengatur jadwal pengingat jam 12:00.
  /// - Jika fitur aktif & belum ada transaksi hari ini sebelum jam 12:00 -> jadwalkan hari ini jam 12:00.
  /// - Jika sudah ada transaksi hari ini (form, chatbot, atau OCR) -> batalkan jadwal hari ini & jadwalkan besok jam 12:00.
  static Future<void> syncDailyTransactionReminder({
    required bool hasTransactionToday,
  }) async {
    _configureLocalTimeZone();

    final enabled = await isDailyReminderEnabled();
    final todayKey = _dateKey(DateTime.now());
    final todayReminderId = 'daily_reminder_$todayKey';

    if (!enabled) {
      await cancelDailyReminder();
      return;
    }

    if (hasTransactionToday) {
      await _removeReminderHistoryById(todayReminderId);
    } else if (DateTime.now().hour >= 12) {
      await _recordReminderEvent(
        id: todayReminderId,
        title: dailyReminderTitle,
        body: dailyReminderBody,
        timeLabel: 'Hari ini · 12:00',
      );
    }

    final hasPermission = await isPermissionGranted();
    if (!hasPermission) return;

    final now = tz.TZDateTime.now(tz.local);
    final todayNoon = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      12,
      0,
      0,
    );
    final tomorrowNoon = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day + 1,
      12,
      0,
      0,
    );

    if (hasTransactionToday) {
      // Sudah catat hari ini: batalkan jadwal hari ini & jadwalkan ulang untuk besok pukul 12:00
      await _scheduleDailyReminderAt(tomorrowNoon);
    } else if (now.isBefore(todayNoon)) {
      // Belum catat & belum lewat jam 12:00: pastikan jadwal hari ini pukul 12:00 aktif
      await _scheduleDailyReminderAt(todayNoon);
    } else {
      // Sudah lewat jam 12:00 & belum catat: jadwalkan besok pukul 12:00 (hari ini tampil di Pusat Notifikasi)
      await _scheduleDailyReminderAt(tomorrowNoon);
    }
  }

  /// Mengecek cepat apakah daftar transaksi yang sudah dimuat mengandung transaksi hari ini.
  static bool hasTransactionInListToday(List<dynamic> transactions) {
    final todayPrefix = _dateKey(DateTime.now());
    for (final item in transactions) {
      if (item is! Map) continue;
      final dateStr = item['date']?.toString().trim() ?? '';
      if (dateStr.startsWith(todayPrefix)) return true;
      if (dateStr.isEmpty) {
        final createdStr = item['created_at']?.toString().trim() ?? '';
        if (createdStr.startsWith(todayPrefix)) return true;
      }
    }
    return false;
  }

  /// Cek apakah sebuah tanggal (string `YYYY-MM-DD` atau `DateTime`) adalah hari ini.
  static bool isTodayDate(DateTime date) {
    final now = DateTime.now();
    return date.year == now.year &&
        date.month == now.month &&
        date.day == now.day;
  }

  static bool isTodayDateString(String? rawDate) {
    if (rawDate == null || rawDate.trim().isEmpty) return true;
    return rawDate.trim().startsWith(_dateKey(DateTime.now()));
  }

  // ─── Cek saat app dibuka / pengingat dinyalakan ──────────────────────────
  static Future<void> checkAndReschedule() async {
    final enabled = await isDailyReminderEnabled();
    if (!enabled) {
      await cancelDailyReminder();
      return;
    }

    final token = ApiService.token;
    if (token == null || token.isEmpty) return;

    try {
      final hasTransaction = await ApiService.hasTransactionToday();
      await syncDailyTransactionReminder(hasTransactionToday: hasTransaction);
    } catch (_) {
      // Jika API offline, tetap jaga jadwal default pukul 12:00
      await syncDailyTransactionReminder(hasTransactionToday: false);
    }
  }

  // ─── Aktifkan setelah user beri izin di settings ─────────────────────────
  static Future<void> activateAfterPermission() async {
    await setDailyReminderEnabled(true);
  }

  // ─── Pusat Notifikasi Lokal & Status Dibaca ──────────────────────────────
  static String _dateKey(DateTime dt) {
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '${dt.year}-$m-$d';
  }

  static Future<Set<String>> _loadReadIds() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getStringList(_readIdsPrefKey) ?? const <String>[];
      return saved.toSet();
    } catch (_) {
      return <String>{};
    }
  }

  static Future<void> _saveReadIds(Set<String> ids) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = ids.toList();
      final trimmed =
          list.length > 100 ? list.sublist(list.length - 100) : list;
      await prefs.setStringList(_readIdsPrefKey, trimmed);
    } catch (_) {}
  }

  static Future<void> _recordReminderEvent({
    required String id,
    required String title,
    required String body,
    required String timeLabel,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawList = prefs.getStringList(_reminderHistoryKey) ?? <String>[];
      final entries = <Map<String, dynamic>>[];

      for (final raw in rawList) {
        try {
          final decoded = jsonDecode(raw);
          if (decoded is Map<String, dynamic> && decoded['id'] != id) {
            entries.add(decoded);
          }
        } catch (_) {}
      }

      entries.insert(0, {
        'id': id,
        'title': title,
        'body': body,
        'time_label': timeLabel,
      });

      final limited = entries.take(6).map(jsonEncode).toList();
      await prefs.setStringList(_reminderHistoryKey, limited);
    } catch (_) {}
  }

  static Future<void> _removeReminderHistoryById(String id) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawList = prefs.getStringList(_reminderHistoryKey);
      if (rawList == null || rawList.isEmpty) return;

      final filtered = <String>[];
      for (final raw in rawList) {
        try {
          final decoded = jsonDecode(raw);
          if (decoded is Map && decoded['id'] == id) continue;
          filtered.add(raw);
        } catch (_) {}
      }
      await prefs.setStringList(_reminderHistoryKey, filtered);
    } catch (_) {}
  }

  static Future<List<AppNotificationItem>> _loadReminderHistory() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawList =
          prefs.getStringList(_reminderHistoryKey) ?? const <String>[];
      final result = <AppNotificationItem>[];
      for (final raw in rawList) {
        try {
          final decoded = jsonDecode(raw);
          if (decoded is Map) {
            final id = decoded['id']?.toString() ?? '';
            final title = decoded['title']?.toString() ?? '';
            final body = decoded['body']?.toString() ?? '';
            final timeLabel =
                decoded['time_label']?.toString() ?? 'Pengingat harian';
            if (id.isNotEmpty && title.isNotEmpty) {
              result.add(
                AppNotificationItem(
                  id: id,
                  title: title,
                  body: body,
                  timeLabel: timeLabel,
                  type: AppNotificationType.dailyReminder,
                  action: AppNotificationAction.addTransaction,
                ),
              );
            }
          }
        } catch (_) {}
      }
      return result;
    } catch (_) {
      return const <AppNotificationItem>[];
    }
  }

  static double _toDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '0') ?? 0.0;
  }

  static Future<T> _safeFetch<T>(
    Future<T> Function() task,
    T fallback,
  ) async {
    try {
      return await task();
    } catch (_) {
      return fallback;
    }
  }

  /// Mengumpulkan notifikasi relevan dari anggaran, utang/piutang, dan pengingat lokal.
  static Future<List<AppNotificationItem>> fetchNotifications() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final todayKey = _dateKey(today);
    final todayReminderId = 'daily_reminder_$todayKey';
    final monthKey = '${now.year}-${now.month.toString().padLeft(2, '0')}';

    final results = await Future.wait<dynamic>([
      _safeFetch<Map<String, dynamic>>(
        ApiService.getBudgets,
        const <String, dynamic>{},
      ),
      _safeFetch<Map<String, dynamic>>(
        () => ApiService.getDebts(status: 'unpaid'),
        const <String, dynamic>{},
      ),
      _safeFetch<bool>(isDailyReminderEnabled, true),
      _safeFetch<bool>(ApiService.hasTransactionToday, true),
      _loadReminderHistory(),
      _loadReadIds(),
    ]);

    final budgetRes = results[0] as Map<String, dynamic>;
    final debtRes = results[1] as Map<String, dynamic>;
    final dailyEnabled = results[2] as bool;
    final hasTxToday = results[3] as bool;
    final reminderHistory = results[4] as List<AppNotificationItem>;
    final readIds = results[5] as Set<String>;

    final items = <AppNotificationItem>[];
    final seenIds = <String>{};

    void addItem(AppNotificationItem item) {
      if (seenIds.add(item.id)) {
        items.add(item.copyWith(isRead: readIds.contains(item.id)));
      }
    }

    // 1. Pengingat harian jam 12:00 jika sudah lewat jam 12:00 & belum mencatat transaksi hari ini
    if (dailyEnabled && !hasTxToday && now.hour >= 12) {
      addItem(
        AppNotificationItem(
          id: todayReminderId,
          title: dailyReminderTitle,
          body: dailyReminderBody,
          timeLabel: 'Hari ini · 12:00',
          type: AppNotificationType.dailyReminder,
          action: AppNotificationAction.addTransaction,
        ),
      );
    }

    // 2. Peringatan batas anggaran bulan ini (>= 80% atau terlewati)
    final rawBudgets = budgetRes['budgets'];
    if (rawBudgets is List) {
      for (final raw in rawBudgets) {
        if (raw is! Map) continue;
        final pct = _toDouble(raw['percentage']);
        final isOver = raw['is_over_limit'] == true || pct >= 100.0;
        final isNear = raw['is_near_limit'] == true || pct >= 80.0;
        if (!isOver && !isNear) continue;

        final id = raw['id']?.toString() ??
            raw['category_id']?.toString() ??
            'unknown';
        final categoryName =
            raw['category_name']?.toString().trim().isNotEmpty == true
                ? raw['category_name'].toString().trim()
                : 'Anggaran';
        final spent = _toDouble(raw['spent_amount']);
        final limit = _toDouble(raw['limit_amount']);
        final pctLabel = pct.round();

        addItem(
          AppNotificationItem(
            id: 'budget_${id}_${monthKey}_${isOver ? 'over' : 'near'}',
            title: isOver
                ? 'Anggaran $categoryName Terlewati'
                : 'Anggaran $categoryName Hampir Penuh',
            body: isOver
                ? 'Pengeluaran mencapai $pctLabel% (${CurrencyService.format(spent)} dari batas ${CurrencyService.format(limit)}).'
                : 'Sudah terpakai $pctLabel% (${CurrencyService.format(spent)} dari ${CurrencyService.format(limit)}).',
            timeLabel: 'Bulan ini',
            type: isOver
                ? AppNotificationType.budgetOver
                : AppNotificationType.budgetWarning,
          ),
        );
      }
    }

    // 3. Pengingat utang / piutang jatuh tempo (terlambat atau <= 7 hari lagi)
    final rawDebts = debtRes['data'];
    if (rawDebts is List) {
      for (final raw in rawDebts) {
        if (raw is! Map) continue;
        final status = raw['status']?.toString().toLowerCase() ?? 'unpaid';
        if (status == 'paid') continue;

        final dueRaw = raw['due_date']?.toString();
        if (dueRaw == null || dueRaw.isEmpty) continue;
        final parsedDue = DateTime.tryParse(dueRaw);
        if (parsedDue == null) continue;

        final dueDate =
            DateTime(parsedDue.year, parsedDue.month, parsedDue.day);
        final diffDays = dueDate.difference(today).inDays;
        if (diffDays > 7) continue;

        final id = raw['id']?.toString() ?? dueRaw;
        final isDebt = (raw['type']?.toString() ?? 'debt') == 'debt';
        final typeLabel = isDebt ? 'Utang' : 'Piutang';
        final person = raw['person_name']?.toString().trim().isNotEmpty == true
            ? raw['person_name'].toString().trim()
            : 'Kontak';
        final remaining = _toDouble(raw['remaining_amount'] ?? raw['amount']);
        final amountText = CurrencyService.format(remaining);

        if (diffDays < 0) {
          final lateDays = -diffDays;
          addItem(
            AppNotificationItem(
              id: 'debt_${id}_overdue_$dueRaw',
              title: '$typeLabel $person Lewat Jatuh Tempo',
              body:
                  'Sisa $amountText telah melewati jatuh tempo $lateDays hari yang lalu.',
              timeLabel: 'Terlambat $lateDays hari',
              type: AppNotificationType.debtOverdue,
            ),
          );
        } else if (diffDays == 0) {
          addItem(
            AppNotificationItem(
              id: 'debt_${id}_today_$dueRaw',
              title: '$typeLabel $person Jatuh Tempo Hari Ini',
              body: 'Sisa $amountText jatuh tempo hari ini. Segera selesaikan.',
              timeLabel: 'Hari ini',
              type: AppNotificationType.debtOverdue,
            ),
          );
        } else {
          addItem(
            AppNotificationItem(
              id: 'debt_${id}_soon_$dueRaw',
              title: 'Jatuh Tempo $typeLabel: $person',
              body: 'Sisa $amountText akan jatuh tempo dalam $diffDays hari.',
              timeLabel: 'Dalam $diffDays hari',
              type: AppNotificationType.debtUpcoming,
            ),
          );
        }
      }
    }

    // 4. Riwayat pengingat harian sebelumnya (kecuali pengingat hari ini jika sudah mencatat)
    if (dailyEnabled) {
      for (final entry in reminderHistory) {
        if (hasTxToday && entry.id == todayReminderId) continue;
        if (!hasTxToday && now.hour < 12 && entry.id == todayReminderId) {
          continue;
        }
        addItem(entry);
      }
    }

    hasUnreadNotifier.value = items.any((item) => !item.isRead);
    return items;
  }

  /// Sinkronkan titik badge hijau pada ikon lonceng tanpa membebani UI.
  static Future<void> refreshUnreadBadge() async {
    try {
      await fetchNotifications();
    } catch (_) {}
  }

  /// Tandai seluruh notifikasi sebagai sudah dibaca & matikan badge lonceng.
  static Future<void> markAllAsRead(List<AppNotificationItem> items) async {
    final readIds = await _loadReadIds();
    for (final item in items) {
      readIds.add(item.id);
    }
    await _saveReadIds(readIds);
    hasUnreadNotifier.value = false;
  }

  /// Tandai satu item notifikasi sebagai sudah dibaca.
  static Future<void> markAsRead(
    String id,
    List<AppNotificationItem> currentItems,
  ) async {
    final readIds = await _loadReadIds();
    readIds.add(id);
    await _saveReadIds(readIds);
    hasUnreadNotifier.value =
        currentItems.any((item) => item.id != id && !item.isRead);
  }
}
