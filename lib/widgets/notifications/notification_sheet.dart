import 'package:flutter/material.dart';

import '../../constants/app_colors.dart';
import '../../services/notification_service.dart';

/// Bottom sheet Pusat Notifikasi yang ringan & reaktif (ValueNotifier + ListView.builder).
class NotificationSheet extends StatefulWidget {
  final bool isDarkMode;
  final Color primaryText;
  final Color secondaryText;
  final VoidCallback onOpenSettings;
  final VoidCallback? onOpenAddTransaction;

  const NotificationSheet({
    super.key,
    required this.isDarkMode,
    required this.primaryText,
    required this.secondaryText,
    required this.onOpenSettings,
    this.onOpenAddTransaction,
  });

  @override
  State<NotificationSheet> createState() => _NotificationSheetState();
}

class _NotificationSheetState extends State<NotificationSheet> {
  final ValueNotifier<bool> _loading = ValueNotifier<bool>(true);
  final ValueNotifier<List<AppNotificationItem>> _items =
      ValueNotifier<List<AppNotificationItem>>(const <AppNotificationItem>[]);
  final ValueNotifier<bool> _markingRead = ValueNotifier<bool>(false);

  @override
  void initState() {
    super.initState();
    _loadNotifications();
  }

  @override
  void dispose() {
    _loading.dispose();
    _items.dispose();
    _markingRead.dispose();
    super.dispose();
  }

  Future<void> _loadNotifications() async {
    _loading.value = true;
    try {
      final fetched = await NotificationService.fetchNotifications();
      if (!mounted) return;
      _items.value = fetched;
    } catch (_) {
      if (!mounted) return;
      _items.value = const <AppNotificationItem>[];
    } finally {
      if (mounted) {
        _loading.value = false;
      }
    }
  }

  Future<void> _markAllAsRead() async {
    if (_markingRead.value) return;
    final current = _items.value;
    if (current.isEmpty || !current.any((item) => !item.isRead)) return;

    _markingRead.value = true;
    try {
      await NotificationService.markAllAsRead(current);
      if (!mounted) return;
      _items.value = current
          .map((item) => item.isRead ? item : item.copyWith(isRead: true))
          .toList(growable: false);
    } finally {
      if (mounted) {
        _markingRead.value = false;
      }
    }
  }

  Future<void> _handleItemTap(AppNotificationItem tapped) async {
    if (!tapped.isRead) {
      final current = _items.value;
      final updated = current
          .map(
            (item) => item.id == tapped.id ? item.copyWith(isRead: true) : item,
          )
          .toList(growable: false);
      _items.value = updated;
      await NotificationService.markAsRead(tapped.id, updated);
    }

    if (tapped.action == AppNotificationAction.addTransaction &&
        widget.onOpenAddTransaction != null &&
        mounted) {
      Navigator.pop(context);
      widget.onOpenAddTransaction!.call();
    }
  }

  void _handleOpenSettings() {
    Navigator.pop(context);
    widget.onOpenSettings();
  }

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.sizeOf(context).height * 0.78;
    final headerIconBg = widget.isDarkMode
        ? const Color(0xFF312E81).withOpacity(0.45)
        : const Color(0xFFEEF2FF);
    final headerIconColor =
        widget.isDarkMode ? const Color(0xFFA5B4FC) : AppColors.primaryBrand;
    final borderCol =
        widget.isDarkMode ? AppColors.borderDark : AppColors.borderLight;

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 5,
                  decoration: BoxDecoration(
                    color: widget.secondaryText.withOpacity(0.3),
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: headerIconBg,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      Icons.notifications_none_rounded,
                      color: headerIconColor,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ValueListenableBuilder<List<AppNotificationItem>>(
                      valueListenable: _items,
                      builder: (_, items, __) {
                        final unreadCount =
                            items.where((item) => !item.isRead).length;
                        final subtitle = items.isEmpty
                            ? 'Ringkasan peringatan & pengingat akun'
                            : unreadCount > 0
                                ? '$unreadCount notifikasi belum dibaca'
                                : 'Semua notifikasi sudah dibaca';
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Pusat Notifikasi',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: widget.primaryText,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              subtitle,
                              style: TextStyle(
                                fontSize: 12,
                                color: widget.secondaryText,
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: ValueListenableBuilder<List<AppNotificationItem>>(
                      valueListenable: _items,
                      builder: (_, items, __) {
                        final hasUnread = items.any((item) => !item.isRead);
                        return ValueListenableBuilder<bool>(
                          valueListenable: _markingRead,
                          builder: (_, marking, ___) {
                            return OutlinedButton.icon(
                              onPressed: (!hasUnread || marking)
                                  ? null
                                  : _markAllAsRead,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: headerIconColor,
                                side: BorderSide(color: borderCol),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 10,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              icon: const Icon(
                                Icons.done_all_rounded,
                                size: 16,
                              ),
                              label: const Text(
                                'Tandai semua dibaca',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: _handleOpenSettings,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: widget.primaryText,
                      side: BorderSide(color: borderCol),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: const Icon(Icons.tune_rounded, size: 16),
                    label: const Text(
                      'Atur Pengingat',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Flexible(
                child: ValueListenableBuilder<bool>(
                  valueListenable: _loading,
                  builder: (_, loading, __) {
                    if (loading) {
                      return const Padding(
                        padding: EdgeInsets.symmetric(vertical: 42),
                        child: Center(
                          child: SizedBox(
                            width: 26,
                            height: 26,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: AppColors.primaryBrand,
                            ),
                          ),
                        ),
                      );
                    }

                    return ValueListenableBuilder<List<AppNotificationItem>>(
                      valueListenable: _items,
                      builder: (_, items, ___) {
                        if (items.isEmpty) {
                          return _NotificationEmptyState(
                            isDarkMode: widget.isDarkMode,
                            primaryText: widget.primaryText,
                            secondaryText: widget.secondaryText,
                          );
                        }

                        return ListView.builder(
                          shrinkWrap: true,
                          itemCount: items.length,
                          padding: const EdgeInsets.only(bottom: 4),
                          itemBuilder: (_, index) {
                            final item = items[index];
                            return Padding(
                              padding: EdgeInsets.only(
                                bottom: index == items.length - 1 ? 0 : 10,
                              ),
                              child: _NotificationTile(
                                item: item,
                                isDarkMode: widget.isDarkMode,
                                primaryText: widget.primaryText,
                                secondaryText: widget.secondaryText,
                                onTap: () => _handleItemTap(item),
                              ),
                            );
                          },
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  final AppNotificationItem item;
  final bool isDarkMode;
  final Color primaryText;
  final Color secondaryText;
  final VoidCallback onTap;

  const _NotificationTile({
    required this.item,
    required this.isDarkMode,
    required this.primaryText,
    required this.secondaryText,
    required this.onTap,
  });

  IconData _iconForType(AppNotificationType type) {
    switch (type) {
      case AppNotificationType.budgetOver:
        return Icons.warning_amber_rounded;
      case AppNotificationType.budgetWarning:
        return Icons.pie_chart_outline_rounded;
      case AppNotificationType.debtOverdue:
        return Icons.event_busy_rounded;
      case AppNotificationType.debtUpcoming:
        return Icons.handshake_outlined;
      case AppNotificationType.dailyReminder:
        return Icons.schedule_rounded;
    }
  }

  Color _accentForType(AppNotificationType type) {
    switch (type) {
      case AppNotificationType.budgetOver:
      case AppNotificationType.debtOverdue:
        return AppColors.expense;
      case AppNotificationType.budgetWarning:
      case AppNotificationType.debtUpcoming:
        return AppColors.warning;
      case AppNotificationType.dailyReminder:
        return AppColors.primaryBrand;
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = _accentForType(item.type);
    final tileBg = item.isRead
        ? (isDarkMode ? AppColors.surfaceDarkHigh : const Color(0xFFF8FAFC))
        : (isDarkMode
            ? const Color(0xFF1E293B)
            : accent.withOpacity(0.06));
    final tileBorder = item.isRead
        ? (isDarkMode ? AppColors.borderDark : AppColors.borderLight)
        : accent.withOpacity(isDarkMode ? 0.45 : 0.28);

    return Material(
      color: tileBg,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: tileBorder),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: accent.withOpacity(isDarkMode ? 0.2 : 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  _iconForType(item.type),
                  size: 19,
                  color: accent,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            item.title,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: item.isRead
                                  ? FontWeight.w600
                                  : FontWeight.w800,
                              color: primaryText,
                            ),
                          ),
                        ),
                        if (!item.isRead) ...[
                          const SizedBox(width: 8),
                          Container(
                            width: 8,
                            height: 8,
                            margin: const EdgeInsets.only(top: 5),
                            decoration: const BoxDecoration(
                              color: Color(0xFF10B981),
                              shape: BoxShape.circle,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.body,
                      style: TextStyle(
                        fontSize: 12.2,
                        height: 1.38,
                        color: secondaryText,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.timeLabel,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: accent,
                            ),
                          ),
                        ),
                        if (item.action ==
                            AppNotificationAction.addTransaction)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Catat sekarang',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: accent,
                                ),
                              ),
                              const SizedBox(width: 2),
                              Icon(
                                Icons.arrow_forward_rounded,
                                size: 13,
                                color: accent,
                              ),
                            ],
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NotificationEmptyState extends StatelessWidget {
  final bool isDarkMode;
  final Color primaryText;
  final Color secondaryText;

  const _NotificationEmptyState({
    required this.isDarkMode,
    required this.primaryText,
    required this.secondaryText,
  });

  @override
  Widget build(BuildContext context) {
    final circleBg =
        isDarkMode ? AppColors.surfaceDarkHigh : const Color(0xFFF1F5F9);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 16),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                color: circleBg,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.notifications_off_outlined,
                size: 28,
                color: secondaryText,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Belum ada notifikasi',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: primaryText,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Peringatan batas anggaran, jadwal jatuh tempo utang/piutang, dan pengingat harian akan muncul di sini.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12.5,
                height: 1.4,
                color: secondaryText,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
