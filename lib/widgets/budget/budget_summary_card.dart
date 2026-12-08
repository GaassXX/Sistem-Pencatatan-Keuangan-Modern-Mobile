import 'package:flutter/material.dart';

import '../../constants/app_colors.dart';
import '../../utils/category_helper.dart';

class BudgetSummaryCard extends StatelessWidget {
  final Map<String, dynamic> summary;
  final String monthName;
  final bool isDark;

  const BudgetSummaryCard({
    super.key,
    required this.summary,
    required this.monthName,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final totalLimit = amountValue(summary['total_limit']);
    final totalSpent = amountValue(summary['total_spent']);
    final totalRemaining = amountValue(summary['total_remaining']);
    final overallPercentage = amountValue(summary['overall_percentage']);
    final remainingPercentage = (100 - overallPercentage).clamp(0, 100);
    final isOverLimit = summary['is_over_limit'] == true;

    final cardBg = isDark ? AppColors.surfaceDark : AppColors.surfaceLight;
    final textColor =
        isDark ? AppColors.textDarkPrimary : AppColors.textPrimary;
    final subTextColor =
        isDark ? AppColors.textDarkSecondary : AppColors.textSecondary;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: isDark ? AppColors.borderDark : AppColors.borderLight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: AppColors.primaryBrand.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.account_balance_wallet_outlined,
                  size: 18,
                  color: AppColors.primaryBrand,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'Total Anggaran vs Terpakai',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.bold,
                  color: textColor,
                ),
              ),
              const Spacer(),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF312E81)
                      : AppColors.brandBlueLight,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  monthName,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primaryBrand,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Total Anggaran',
                    style: TextStyle(fontSize: 11.5, color: subTextColor),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    formatRupiahTx(totalLimit),
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: textColor,
                    ),
                  ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    'Terpakai',
                    style: TextStyle(fontSize: 11.5, color: subTextColor),
                  ),
                  const SizedBox(height: 4),
                  RichText(
                    text: TextSpan(
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primaryBrand,
                      ),
                      children: [
                        TextSpan(text: formatRupiahTx(totalSpent)),
                        TextSpan(
                          text: ' (${overallPercentage.round()}%)',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          RepaintBoundary(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: totalLimit > 0
                    ? (totalSpent / totalLimit).clamp(0.0, 1.0)
                    : 0.0,
                minHeight: 8,
                backgroundColor: isDark
                    ? AppColors.surfaceDarkHigh
                    : AppColors.brandBlueLight,
                valueColor: AlwaysStoppedAnimation<Color>(
                  isOverLimit ? AppColors.expense : AppColors.primaryBrand,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Sisa Kuota: ${formatRupiahTx(totalRemaining)}',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: subTextColor,
                ),
              ),
              Text(
                'Tersisa ${remainingPercentage.round()}%',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: subTextColor,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
