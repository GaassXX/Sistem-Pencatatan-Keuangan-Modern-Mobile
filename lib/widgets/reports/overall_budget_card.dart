import 'package:flutter/material.dart';

import '../../constants/app_colors.dart';
import '../../utils/category_helper.dart';

class OverallBudgetCard extends StatelessWidget {
  final bool isDark;
  final Map<String, dynamic> budgetSummary;
  final VoidCallback onManageBudget;

  const OverallBudgetCard({
    super.key,
    required this.isDark,
    required this.budgetSummary,
    required this.onManageBudget,
  });

  @override
  Widget build(BuildContext context) {
    final textColor =
        isDark ? AppColors.textDarkPrimary : AppColors.textPrimary;
    final secondaryText =
        isDark ? AppColors.textDarkSecondary : AppColors.textSecondary;

    final totalLimit = amountValue(budgetSummary['total_limit']);
    final totalSpent = amountValue(budgetSummary['total_spent']);
    final totalRemaining = amountValue(budgetSummary['total_remaining']);
    final overallPercent = budgetSummary['overall_percentage'] != null
        ? amountValue(budgetSummary['overall_percentage'])
        : 0.0;
    final hasBudget = totalLimit > 0;
    final isOver = budgetSummary['is_over_limit'] == true ||
        (hasBudget && totalSpent > totalLimit);
    final isNear = overallPercent >= 80.0 && !isOver;

    final Color statusColor;
    final Color badgeBg;
    final String badgeText;

    if (isOver) {
      statusColor = const Color(0xFFEF4444);
      badgeBg = const Color(0xFFFEE2E2);
      badgeText = 'Melebihi Batas!';
    } else if (isNear) {
      statusColor = const Color(0xFFF59E0B);
      badgeBg = const Color(0xFFFEF3C7);
      badgeText = '${overallPercent.toInt()}% (Waspada)';
    } else {
      statusColor = const Color(0xFF10B981);
      badgeBg = isDark ? const Color(0xFF0F3924) : const Color(0xFFD1FAE5);
      badgeText = '${overallPercent.toInt()}% (Aman)';
    }

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isOver
              ? const Color(0xFFEF4444)
              : (isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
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
                      color: const Color(0xFF10B981).withOpacity(0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.account_balance_wallet_outlined,
                      color: Color(0xFF10B981),
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Ringkasan Total Anggaran',
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: textColor,
                        ),
                      ),
                      Text(
                        'Akumulasi seluruh batas pengeluaran',
                        style: TextStyle(fontSize: 11.5, color: secondaryText),
                      ),
                    ],
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: isDark ? statusColor.withOpacity(0.18) : badgeBg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  hasBudget ? badgeText : 'Belum Ada',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: statusColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color:
                  isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Total Limit',
                        style: TextStyle(fontSize: 10.5, color: secondaryText),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        hasBudget ? formatRupiahTx(totalLimit) : 'Rp 0',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: textColor,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Terpakai',
                        style: TextStyle(fontSize: 10.5, color: secondaryText),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        formatRupiahTx(totalSpent),
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: isOver ? Colors.red : textColor,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Sisa',
                        style: TextStyle(fontSize: 10.5, color: secondaryText),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        formatRupiahTx(totalRemaining),
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF10B981),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: LinearProgressIndicator(
              value: hasBudget ? (totalSpent / totalLimit).clamp(0.0, 1.0) : 0.0,
              minHeight: 6,
              backgroundColor:
                  isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
              valueColor: AlwaysStoppedAnimation<Color>(statusColor),
            ),
          ),
          const SizedBox(height: 12),
          InkWell(
            onTap: onManageBudget,
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    hasBudget
                        ? 'Kelola rincian anggaran per kategori'
                        : 'Tentukan batas anggaran sekarang',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF5B4DFF),
                    ),
                  ),
                  const Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 12,
                    color: Color(0xFF5B4DFF),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
