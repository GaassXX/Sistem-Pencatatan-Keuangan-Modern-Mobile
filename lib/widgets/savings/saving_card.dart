import 'package:flutter/material.dart';

import '../../constants/app_colors.dart';
import '../../utils/category_helper.dart';

class SavingCard extends StatelessWidget {
  final dynamic saving;
  final bool isDark;
  final IconData icon;
  final String daysLabel;
  final VoidCallback onDeposit;
  final VoidCallback onHistory;
  final VoidCallback onDelete;

  const SavingCard({
    super.key,
    required this.saving,
    required this.isDark,
    required this.icon,
    required this.daysLabel,
    required this.onDeposit,
    required this.onHistory,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final isCompleted = (saving['status'] ?? '') == 'completed';
    final progress = (amountValue(saving['progress']) / 100).clamp(0.0, 1.0);
    final remaining = amountValue(saving['remaining_amount']);
    final cardColor = isDark ? AppColors.surfaceDark : Colors.white;
    final borderColor = isCompleted
        ? AppColors.income
        : (isDark ? AppColors.borderDark : AppColors.borderLight);

    // Tanpa blur shadow berat agar scroll SliverList tetap mulus pada Android < 10.
    return Container(
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderColor, width: isCompleted ? 1.5 : 1),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: isCompleted
                        ? AppColors.income.withOpacity(0.12)
                        : AppColors.primaryBrand.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Center(
                    child: Icon(
                      icon,
                      size: 22,
                      color: isCompleted
                          ? AppColors.income
                          : AppColors.primaryBrand,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        saving['name']?.toString() ?? '',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                          color: isDark
                              ? AppColors.textDarkPrimary
                              : AppColors.textPrimary,
                        ),
                      ),
                      if (saving['description'] != null &&
                          saving['description'].toString().isNotEmpty)
                        Text(
                          saving['description'].toString(),
                          style: TextStyle(
                            fontSize: 12,
                            color: isDark
                                ? AppColors.textDarkSecondary
                                : AppColors.textSecondary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      if (saving['category'] != null &&
                          saving['category'].toString().isNotEmpty)
                        Container(
                          margin: const EdgeInsets.only(top: 4),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primaryBrand.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            saving['category'].toString(),
                            style: const TextStyle(
                              fontSize: 10,
                              color: AppColors.primaryBrand,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: isCompleted
                        ? AppColors.income.withOpacity(0.12)
                        : AppColors.primaryBrand.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    isCompleted
                        ? 'Lunas'
                        : '${amountValue(saving['progress']).toStringAsFixed(0)}%',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: isCompleted
                          ? AppColors.income
                          : AppColors.primaryBrand,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            RepaintBoundary(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: LinearProgressIndicator(
                  value: progress,
                  backgroundColor:
                      isDark ? AppColors.borderDark : AppColors.borderLight,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    isCompleted ? AppColors.income : AppColors.primaryBrand,
                  ),
                  minHeight: 10,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.savings_rounded,
                      size: 14,
                      color: AppColors.income,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      formatRupiahTx(saving['current_amount']),
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.income,
                      ),
                    ),
                  ],
                ),
                Text(
                  '/ ${formatRupiahTx(saving['target_amount'])}',
                  style: TextStyle(
                    fontSize: 13,
                    color: isDark
                        ? AppColors.textDarkSecondary
                        : AppColors.textSecondary,
                  ),
                ),
              ],
            ),
            if (!isCompleted && (remaining > 0 || daysLabel.isNotEmpty)) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  if (remaining > 0) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF59E0B).withOpacity(0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'Kurang ${formatRupiahTx(remaining)} lagi',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFFF59E0B),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  if (daysLabel.isNotEmpty)
                    Flexible(
                      child: Text(
                        daysLabel,
                        style: TextStyle(
                          fontSize: 11,
                          color: isDark
                              ? AppColors.textDarkSecondary
                              : AppColors.textSecondary,
                        ),
                      ),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 14),
            const Divider(height: 1),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: isCompleted ? null : onDeposit,
                    icon: const Icon(
                      Icons.account_balance_wallet_rounded,
                      size: 16,
                    ),
                    label: const Text(
                      'Setor',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.income,
                      side: BorderSide(
                        color: isCompleted
                            ? (isDark
                                ? AppColors.borderDark
                                : AppColors.borderLight)
                            : AppColors.income,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onHistory,
                    icon: const Icon(Icons.history_rounded, size: 16),
                    label: const Text(
                      'Riwayat',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: isDark
                          ? AppColors.textDarkSecondary
                          : AppColors.textSecondary,
                      side: BorderSide(
                        color: isDark
                            ? AppColors.borderDark
                            : AppColors.borderLight,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: onDelete,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.red,
                    side: const BorderSide(color: Colors.red),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    minimumSize: Size.zero,
                  ),
                  child: const Icon(Icons.delete_outline_rounded, size: 18),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
