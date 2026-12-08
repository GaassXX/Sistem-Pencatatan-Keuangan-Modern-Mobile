import 'package:flutter/material.dart';

import '../../constants/app_colors.dart';
import '../../utils/category_helper.dart';

class BudgetCategoryCard extends StatelessWidget {
  final dynamic budget;
  final bool isDark;
  final VoidCallback onEdit;

  const BudgetCategoryCard({
    super.key,
    required this.budget,
    required this.isDark,
    required this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    final cardBg = isDark ? AppColors.surfaceDark : AppColors.surfaceLight;
    final textColor =
        isDark ? AppColors.textDarkPrimary : AppColors.textPrimary;
    final subTextColor =
        isDark ? AppColors.textDarkSecondary : AppColors.textSecondary;

    final catName = budget['category_name']?.toString() ?? 'Kategori';
    final limit = amountValue(budget['limit_amount']);
    final spent = amountValue(budget['spent_amount']);
    final percentage = limit > 0 ? (spent / limit * 100) : 0.0;
    final isOver = budget['is_over_limit'] == true || spent > limit;
    final isNear = budget['is_near_limit'] == true || (percentage >= 80 && !isOver);

    final Color badgeBg;
    final Color badgeText;
    final String badgeLabel;
    final Color progressColor;

    if (isOver) {
      badgeBg = AppColors.expenseLight;
      badgeText = const Color(0xFFBE123C);
      badgeLabel = '${percentage.round()}% Overbudget!';
      progressColor = const Color(0xFF991B1B);
    } else if (isNear) {
      badgeBg = AppColors.warningLight;
      badgeText = const Color(0xFFC2410C);
      badgeLabel = '${percentage.round()}% Waspada';
      progressColor = const Color(0xFF92400E);
    } else {
      badgeBg = AppColors.incomeLight;
      badgeText = const Color(0xFF047857);
      badgeLabel = '${percentage.round()}% Aman';
      progressColor = const Color(0xFF065F46);
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isOver
              ? const Color(0xFFFECDD3)
              : (isDark ? AppColors.borderDark : AppColors.borderLight),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color:
                      isDark ? AppColors.bgDark : categoryBackground(catName),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  categoryIcon(catName),
                  size: 22,
                  color:
                      isDark ? AppColors.accent : categoryIconColor(catName),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      catName,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: textColor,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Batas ${formatRupiahTx(limit)}',
                      style: TextStyle(fontSize: 12, color: subTextColor),
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  badgeLabel,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: badgeText,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: onEdit,
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppColors.surfaceDarkHigh
                        : const Color(0xFFF1F5F9),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.edit_outlined,
                    size: 15,
                    color: subTextColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                isOver ? 'Defisit Pengeluaran' : 'Sisa Anggaran',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: isOver ? const Color(0xFFBE123C) : subTextColor,
                ),
              ),
              Text(
                isOver
                    ? '-${formatRupiahTx((spent - limit).abs())}'
                    : formatRupiahTx(
                        (limit - spent).clamp(0, double.infinity),
                      ),
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: isOver ? const Color(0xFFBE123C) : textColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          RepaintBoundary(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: limit > 0 ? (spent / limit).clamp(0.0, 1.0) : 0.0,
                minHeight: 6,
                backgroundColor: isDark
                    ? AppColors.surfaceDarkHigh
                    : const Color(0xFFF1F5F9),
                valueColor: AlwaysStoppedAnimation<Color>(progressColor),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
