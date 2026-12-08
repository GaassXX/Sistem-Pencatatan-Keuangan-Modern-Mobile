import 'package:flutter/material.dart';

import '../../constants/app_colors.dart';
import '../../utils/category_helper.dart';
import 'donut_chart.dart';

class CategoryDonutCard extends StatelessWidget {
  final bool isDark;
  final List<CategoryDonutData> donutItems;
  final double totalPeriodExpense;
  final String badgeLabel;

  const CategoryDonutCard({
    super.key,
    required this.isDark,
    required this.donutItems,
    required this.totalPeriodExpense,
    required this.badgeLabel,
  });

  @override
  Widget build(BuildContext context) {
    final textColor =
        isDark ? AppColors.textDarkPrimary : AppColors.textPrimary;
    final secondaryText =
        isDark ? AppColors.textDarkSecondary : AppColors.textSecondary;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.expense.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.donut_large_rounded,
                      color: AppColors.expense,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Kategori Pengeluaran',
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: textColor,
                        ),
                      ),
                      Text(
                        'Distribusi porsi biaya',
                        style: TextStyle(fontSize: 11.5, color: secondaryText),
                      ),
                    ],
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFF5B4DFF).withOpacity(0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  badgeLabel,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF5B4DFF),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Center(
            child: DonutChartWidget(
              items: donutItems,
              centerTitle: 'Total Pengeluaran',
              centerSubtitle: formatShortRupiah(totalPeriodExpense),
            ),
          ),
        ],
      ),
    );
  }
}
