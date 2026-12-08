import 'package:flutter/material.dart';

import '../../constants/app_colors.dart';
import '../../utils/date_helper.dart';

/// Mode periode aktif pada halaman Riwayat Transaksi.
enum TransactionPeriodMode {
  today,
  last7Days,
  month,
  year,
  specificDate,
}

/// Bar filter periode 1 baris di atas kartu Arus Kas:
/// `[Dropdown Periode]  < label >  [Search] [Filter]`
class TransactionPeriodBar extends StatelessWidget {
  final TransactionPeriodMode mode;
  final String modeLabel;
  final String navigatorLabel;
  final bool isSearchOpen;
  final bool hasActiveCategory;
  final VoidCallback onOpenPeriodDropdown;
  final VoidCallback onTapNavigatorLabel;
  final VoidCallback onPrevPeriod;
  final VoidCallback onNextPeriod;
  final VoidCallback onToggleSearch;
  final VoidCallback onTapFilter;

  const TransactionPeriodBar({
    super.key,
    required this.mode,
    required this.modeLabel,
    required this.navigatorLabel,
    required this.isSearchOpen,
    required this.hasActiveCategory,
    required this.onOpenPeriodDropdown,
    required this.onTapNavigatorLabel,
    required this.onPrevPeriod,
    required this.onNextPeriod,
    required this.onToggleSearch,
    required this.onTapFilter,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaceColor = Theme.of(context).colorScheme.surface;
    final borderColor = isDark ? AppColors.borderDark : AppColors.borderLight;
    final textColor = Theme.of(context).colorScheme.onSurface;
    final mutedColor =
        isDark ? AppColors.textDarkSecondary : AppColors.textSecondary;

    return Row(
      children: [
        // 1. Pill Dropdown Periode (warna primaryBrand)
        Material(
          color: AppColors.primaryBrand,
          borderRadius: const BorderRadius.all(Radius.circular(20)),
          child: InkWell(
            onTap: onOpenPeriodDropdown,
            borderRadius: const BorderRadius.all(Radius.circular(20)),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.calendar_today_rounded,
                    size: 13.5,
                    color: Colors.white,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    modeLabel,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 2),
                  const Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 16,
                    color: Colors.white,
                  ),
                ],
              ),
            ),
          ),
        ),

        const SizedBox(width: 6),

        // 2. Navigasi < label >
        Expanded(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _NavChevronButton(
                icon: Icons.chevron_left_rounded,
                color: mutedColor,
                onTap: onPrevPeriod,
              ),
              Flexible(
                child: GestureDetector(
                  onTap: onTapNavigatorLabel,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: Text(
                      navigatorLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: textColor,
                      ),
                    ),
                  ),
                ),
              ),
              _NavChevronButton(
                icon: Icons.chevron_right_rounded,
                color: mutedColor,
                onTap: onNextPeriod,
              ),
            ],
          ),
        ),

        const SizedBox(width: 6),

        // 3. Tombol Search
        _SquareIconButton(
          icon: Icons.search_rounded,
          active: isSearchOpen,
          surfaceColor: surfaceColor,
          borderColor: borderColor,
          iconColor: mutedColor,
          onTap: onToggleSearch,
        ),

        const SizedBox(width: 6),

        // 4. Tombol Filter Kategori
        _SquareIconButton(
          icon: Icons.filter_list_rounded,
          active: hasActiveCategory,
          surfaceColor: surfaceColor,
          borderColor: borderColor,
          iconColor: mutedColor,
          onTap: onTapFilter,
        ),
      ],
    );
  }
}

/// Menampilkan modal bottom sheet dropdown `"Tampilkan periode"`.
Future<void> showPeriodDropdownSheet({
  required BuildContext context,
  required TransactionPeriodMode currentMode,
  required ValueChanged<TransactionPeriodMode> onSelectMode,
}) async {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final sevenDaysAgo = today.subtract(const Duration(days: 6));
  final lastDayOfMonth = DateTime(now.year, now.month + 1, 0).day;

  final todayPreview = '${today.day} ${monthName(today.month)}';
  final last7Preview = sevenDaysAgo.month == today.month
      ? '${sevenDaysAgo.day} – ${today.day} ${monthName(today.month)}'
      : '${sevenDaysAgo.day} ${monthName(sevenDaysAgo.month)} – ${today.day} ${monthName(today.month)}';
  final monthPreview = '1 – $lastDayOfMonth ${monthName(now.month)}';
  final yearPreview = '${now.year}';

  final options = [
    (TransactionPeriodMode.today, 'Hari ini', todayPreview),
    (TransactionPeriodMode.last7Days, '7 Hari terakhir', last7Preview),
    (TransactionPeriodMode.month, 'Bulan ini', monthPreview),
    (TransactionPeriodMode.year, 'Tahun ini', yearPreview),
    (TransactionPeriodMode.specificDate, 'Pilih tanggal...', 'Kustom'),
  ];

  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: Theme.of(context).colorScheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetCtx) {
      final textColor = Theme.of(sheetCtx).colorScheme.onSurface;
      final mutedColor =
          isDark ? AppColors.textDarkSecondary : AppColors.textSecondary;

      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(0, 12, 0, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Handle bar
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppColors.borderDark
                        : const Color(0xFFCBD5E1),
                    borderRadius: const BorderRadius.all(Radius.circular(10)),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Text(
                  'Tampilkan periode',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: textColor,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              ...options.map((opt) {
                final mode = opt.$1;
                final title = opt.$2;
                final preview = opt.$3;
                final isSelected = mode == currentMode;

                return Material(
                  color: isSelected
                      ? AppColors.primaryBrand.withOpacity(isDark ? 0.16 : 0.08)
                      : Colors.transparent,
                  child: InkWell(
                    onTap: () {
                      Navigator.pop(sheetCtx);
                      onSelectMode(mode);
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 14,
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 20,
                            height: 20,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: isSelected
                                    ? AppColors.primaryBrand
                                    : mutedColor.withOpacity(0.55),
                                width: isSelected ? 6 : 1.6,
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Text(
                              title,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: isSelected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: textColor,
                              ),
                            ),
                          ),
                          Text(
                            preview,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                              color: mutedColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ],
          ),
        ),
      );
    },
  );
}

class _NavChevronButton extends StatelessWidget {
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _NavChevronButton({
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: const BorderRadius.all(Radius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Icon(icon, size: 18, color: color),
      ),
    );
  }
}

class _SquareIconButton extends StatelessWidget {
  final IconData icon;
  final bool active;
  final Color surfaceColor;
  final Color borderColor;
  final Color iconColor;
  final VoidCallback onTap;

  const _SquareIconButton({
    required this.icon,
    required this.active,
    required this.surfaceColor,
    required this.borderColor,
    required this.iconColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: active
          ? AppColors.primaryBrand.withOpacity(0.12)
          : surfaceColor,
      borderRadius: const BorderRadius.all(Radius.circular(11)),
      child: InkWell(
        onTap: onTap,
        borderRadius: const BorderRadius.all(Radius.circular(11)),
        child: Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            borderRadius: const BorderRadius.all(Radius.circular(11)),
            border: Border.all(
              color: active ? AppColors.primaryBrand : borderColor,
            ),
          ),
          child: Icon(
            icon,
            size: 17,
            color: active ? AppColors.primaryBrand : iconColor,
          ),
        ),
      ),
    );
  }
}
