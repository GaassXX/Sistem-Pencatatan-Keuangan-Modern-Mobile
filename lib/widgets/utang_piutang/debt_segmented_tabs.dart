import 'package:flutter/material.dart';

import '../../constants/app_colors.dart';

class DebtSegmentedTabs extends StatelessWidget {
  final int selectedTab; // 0 = Utang, 1 = Piutang
  final int utangCount;
  final int piutangCount;
  final ValueChanged<int> onTabChanged;

  const DebtSegmentedTabs({
    super.key,
    required this.selectedTab,
    required this.utangCount,
    required this.piutangCount,
    required this.onTabChanged,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final containerBg =
        isDark ? const Color(0xFF1E293B) : const Color(0xFFEEF2F6);

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: containerBg,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        children: [
          Expanded(
            child: _DebtTabItem(
              title: 'Utang',
              count: utangCount,
              isSelected: selectedTab == 0,
              onTap: () => onTabChanged(0),
              isDark: isDark,
            ),
          ),
          Expanded(
            child: _DebtTabItem(
              title: 'Piutang',
              count: piutangCount,
              isSelected: selectedTab == 1,
              onTap: () => onTabChanged(1),
              isDark: isDark,
            ),
          ),
        ],
      ),
    );
  }
}

class _DebtTabItem extends StatelessWidget {
  static const Color _activeColor = Color(0xFF5B4DFF);

  final String title;
  final int count;
  final bool isSelected;
  final VoidCallback onTap;
  final bool isDark;

  const _DebtTabItem({
    required this.title,
    required this.count,
    required this.isSelected,
    required this.onTap,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final inactiveTextColor =
        isDark ? AppColors.textDarkSecondary : const Color(0xFF64748B);

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          color: isSelected ? _activeColor : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              title,
              style: TextStyle(
                fontSize: 13,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: isSelected ? Colors.white : inactiveTextColor,
              ),
            ),
            const SizedBox(width: 7),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: isSelected
                    ? Colors.white.withOpacity(0.25)
                    : (isDark
                        ? const Color(0xFF334155)
                        : const Color(0xFFE2E8F0)),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '$count',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: isSelected ? Colors.white : inactiveTextColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
