import 'package:flutter/material.dart';

import '../../services/notification_service.dart';
import '../../services/permission_service.dart';

class NotificationSettingsSheet extends StatefulWidget {
  final bool initialGranted;
  final bool initialDailyEnabled;
  final bool isDarkMode;
  final Color limeColor;
  final Color primaryText;
  final Color secondaryText;
  final VoidCallback? onPermissionChanged;

  const NotificationSettingsSheet({
    super.key,
    required this.initialGranted,
    required this.initialDailyEnabled,
    required this.isDarkMode,
    required this.limeColor,
    required this.primaryText,
    required this.secondaryText,
    this.onPermissionChanged,
  });

  @override
  State<NotificationSettingsSheet> createState() =>
      _NotificationSettingsSheetState();
}

class _NotificationSettingsSheetState extends State<NotificationSettingsSheet> {
  late final ValueNotifier<bool> _isGranted;
  late final ValueNotifier<bool> _dailyEnabled;
  final ValueNotifier<bool> _sendingTest = ValueNotifier<bool>(false);

  @override
  void initState() {
    super.initState();
    _isGranted = ValueNotifier<bool>(widget.initialGranted);
    _dailyEnabled = ValueNotifier<bool>(widget.initialDailyEnabled);
  }

  @override
  void dispose() {
    _isGranted.dispose();
    _dailyEnabled.dispose();
    _sendingTest.dispose();
    super.dispose();
  }

  Future<void> _handleDailyToggle(bool val) async {
    if (val && !_isGranted.value) {
      final granted =
          await PermissionService.requestNotificationPermission(context);
      final currentStatus = await PermissionService.isNotificationGranted();
      if (!mounted) return;
      _isGranted.value = currentStatus;
      widget.onPermissionChanged?.call();
      if (!granted && !currentStatus) {
        _dailyEnabled.value = false;
        return;
      }
    }

    _dailyEnabled.value = val;
    await NotificationService.setDailyReminderEnabled(val);
  }

  Future<void> _handleSendTestNotification() async {
    if (_sendingTest.value) return;

    _sendingTest.value = true;
    try {
      if (!_isGranted.value) {
        final granted =
            await PermissionService.requestNotificationPermission(context);
        final currentStatus = await PermissionService.isNotificationGranted();
        if (!mounted) return;
        _isGranted.value = currentStatus;
        widget.onPermissionChanged?.call();
        if (!granted && !currentStatus) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Aktifkan izin notifikasi terlebih dahulu untuk mengirim tes ke HP.',
              ),
              backgroundColor: Colors.redAccent,
            ),
          );
          return;
        }
      }

      final sent =
          await NotificationService.showTestDailyReminderNotification();
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            sent
                ? 'Notifikasi tes dikirim! Cek status bar HP Anda.'
                : 'Gagal menampilkan notifikasi. Pastikan izin notifikasi aktif di pengaturan HP.',
          ),
          backgroundColor: sent ? const Color(0xFF10B981) : Colors.redAccent,
        ),
      );
    } finally {
      if (mounted) {
        _sendingTest.value = false;
      }
    }
  }

  Future<void> _handlePermissionButton() async {
    if (_isGranted.value) {
      await PermissionService.requestNotificationPermission(context);
      return;
    }

    final granted =
        await PermissionService.requestNotificationPermission(context);
    final currentStatus = await PermissionService.isNotificationGranted();
    if (!mounted) return;

    _isGranted.value = currentStatus;
    widget.onPermissionChanged?.call();

    if (granted) {
      await NotificationService.activateAfterPermission();
      if (!mounted) return;
      _dailyEnabled.value = true;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Izin notifikasi & pengingat harian berhasil diaktifkan!',
          ),
          backgroundColor: Color(0xFF10B981),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 18, 24, 24),
        child: ValueListenableBuilder<bool>(
          valueListenable: _isGranted,
          builder: (context, isGranted, _) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 45,
                    height: 5,
                    decoration: BoxDecoration(
                      color: widget.secondaryText.withOpacity(0.3),
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: widget.limeColor.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        Icons.notifications_active_outlined,
                        color: widget.limeColor,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Notifikasi & Pengingat',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: widget.primaryText,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            isGranted
                                ? 'Izin notifikasi aktif'
                                : 'Izin notifikasi belum aktif',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: isGranted
                                  ? const Color(0xFF10B981)
                                  : Colors.amber.shade800,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: widget.isDarkMode
                        ? const Color(0xFF0F172A)
                        : const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: widget.isDarkMode
                          ? const Color(0xFF334155)
                          : const Color(0xFFE2E8F0),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _NotificationBenefitRow(
                        icon: Icons.check_circle_outline,
                        text: 'Pengingat jatuh tempo utang & piutang',
                        secondaryText: widget.secondaryText,
                      ),
                      const SizedBox(height: 10),
                      _NotificationBenefitRow(
                        icon: Icons.check_circle_outline,
                        text:
                            'Peringatan saat pengeluaran melebihi batas anggaran',
                        secondaryText: widget.secondaryText,
                      ),
                      const SizedBox(height: 10),
                      _NotificationBenefitRow(
                        icon: Icons.notifications_active_outlined,
                        text: 'Pengingat catat transaksi harian jam 12.00',
                        secondaryText: widget.secondaryText,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: widget.isDarkMode
                        ? const Color(0xFF1E293B)
                        : Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: widget.isDarkMode
                          ? const Color(0xFF334155)
                          : const Color(0xFFE2E8F0),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: const Color(0xFF7417F6).withOpacity(0.1),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.schedule_rounded,
                          color: Color(0xFF7417F6),
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Pengingat Catat Harian (12:00)',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: widget.primaryText,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Ingatkan jam 12:00 siang jika belum mencatat transaksi hari ini',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: widget.secondaryText,
                                height: 1.3,
                              ),
                            ),
                          ],
                        ),
                      ),
                      ValueListenableBuilder<bool>(
                        valueListenable: _dailyEnabled,
                        builder: (_, dailyEnabled, __) {
                          return Switch(
                            value: dailyEnabled,
                            activeColor: const Color(0xFF7417F6),
                            onChanged: _handleDailyToggle,
                          );
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: ValueListenableBuilder<bool>(
                    valueListenable: _sendingTest,
                    builder: (_, sendingTest, __) {
                      return OutlinedButton.icon(
                        onPressed:
                            sendingTest ? null : _handleSendTestNotification,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: widget.isDarkMode
                              ? const Color(0xFFA5B4FC)
                              : const Color(0xFF4F46E5),
                          side: BorderSide(
                            color: widget.isDarkMode
                                ? const Color(0xFF4F46E5)
                                : const Color(0xFFC7D2FE),
                          ),
                          backgroundColor: widget.isDarkMode
                              ? const Color(0xFF312E81).withOpacity(0.28)
                              : const Color(0xFFEEF2FF),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon: sendingTest
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Color(0xFF4F46E5),
                                ),
                              )
                            : const Icon(
                                Icons.notifications_active_outlined,
                                size: 18,
                              ),
                        label: Text(
                          sendingTest
                              ? 'Mengirim Notifikasi Tes...'
                              : 'Kirim Notifikasi Tes ke HP',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13.5,
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton.icon(
                    onPressed: _handlePermissionButton,
                    icon: Icon(
                      isGranted
                          ? Icons.settings_outlined
                          : Icons.notifications_active,
                      size: 18,
                    ),
                    label: Text(
                      isGranted
                          ? 'Buka Pengaturan Notifikasi'
                          : 'Aktifkan Izin Notifikasi',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isGranted
                          ? const Color(0xFF334155)
                          : const Color(0xFF10B981),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      elevation: 0,
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _NotificationBenefitRow extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color secondaryText;

  const _NotificationBenefitRow({
    required this.icon,
    required this.text,
    required this.secondaryText,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: const Color(0xFF10B981)),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 12,
              color: secondaryText,
              height: 1.3,
            ),
          ),
        ),
      ],
    );
  }
}
