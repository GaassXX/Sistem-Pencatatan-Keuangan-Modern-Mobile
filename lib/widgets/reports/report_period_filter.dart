import 'package:flutter/material.dart';

import '../../constants/app_colors.dart';
import '../../utils/report_calculator.dart';

class ReportPeriodFilter extends StatelessWidget {
  final String dateRangeLabel;
  final ReportFilterType filterType;
  final bool isDark;
  final VoidCallback onOpenMonthPicker;
  final void Function(DateTime month, ReportFilterType filter) onSelectFilter;

  const ReportPeriodFilter({
    super.key,
    required this.dateRangeLabel,
    required this.filterType,
    required this.isDark,
    required this.onOpenMonthPicker,
    required this.onSelectFilter,
  });

  @override
  Widget build(BuildContext context) {
    final textColor =
        isDark ? AppColors.textDarkPrimary : AppColors.textPrimary;
    final secondaryText =
        isDark ? AppColors.textDarkSecondary : AppColors.textSecondary;
    final now = DateTime.now();
    final currentQ = ReportCalculator.getQuarter(now.month);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          onTap: onOpenMonthPicker,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E293B) : Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color:
                    isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.calendar_today_outlined,
                  size: 18,
                  color: Color(0xFF5B4DFF),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    dateRangeLabel,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: textColor,
                    ),
                  ),
                ),
                Icon(Icons.expand_more, size: 20, color: secondaryText),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _QuickPeriodPill(
                label: 'Bulan Ini',
                isSelected: filterType == ReportFilterType.thisMonth,
                isDark: isDark,
                onTap: () => onSelectFilter(
                  DateTime(now.year, now.month),
                  ReportFilterType.thisMonth,
                ),
              ),
              const SizedBox(width: 8),
              _QuickPeriodPill(
                label: 'Bulan Lalu',
                isSelected: filterType == ReportFilterType.lastMonth,
                isDark: isDark,
                onTap: () => onSelectFilter(
                  DateTime(now.year, now.month - 1),
                  ReportFilterType.lastMonth,
                ),
              ),
              const SizedBox(width: 8),
              _QuickPeriodPill(
                label: 'Q$currentQ ${now.year}',
                isSelected: filterType == ReportFilterType.quarter,
                isDark: isDark,
                onTap: () => onSelectFilter(
                  DateTime(now.year, (currentQ - 1) * 3 + 1),
                  ReportFilterType.quarter,
                ),
              ),
              const SizedBox(width: 8),
              _QuickPeriodPill(
                label: 'Tahun ${now.year}',
                isSelected: filterType == ReportFilterType.year,
                isDark: isDark,
                onTap: () => onSelectFilter(
                  DateTime(now.year, 1),
                  ReportFilterType.year,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _QuickPeriodPill extends StatelessWidget {
  static const Color _activeColor = Color(0xFF5B4DFF);

  final String label;
  final bool isSelected;
  final bool isDark;
  final VoidCallback onTap;

  const _QuickPeriodPill({
    required this.label,
    required this.isSelected,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected
              ? _activeColor
              : (isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9)),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected
                ? _activeColor
                : (isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            color: isSelected
                ? Colors.white
                : (isDark
                    ? AppColors.textDarkSecondary
                    : const Color(0xFF475569)),
          ),
        ),
      ),
    );
  }
}
