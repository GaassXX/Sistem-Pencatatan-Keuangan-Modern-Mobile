import 'package:flutter/material.dart';

import '../../constants/app_colors.dart';

class BudgetEmptyState extends StatelessWidget {
  final bool isDark;
  final VoidCallback onCreateBudget;

  const BudgetEmptyState({
    super.key,
    required this.isDark,
    required this.onCreateBudget,
  });

  @override
  Widget build(BuildContext context) {
    final cardBg = isDark ? AppColors.surfaceDark : AppColors.surfaceLight;
    final subTextColor =
        isDark ? AppColors.textDarkSecondary : AppColors.textSecondary;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? AppColors.borderDark : AppColors.borderLight,
        ),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.pie_chart_outline_rounded,
            size: 40,
            color: Color(0xFF94A3B8),
          ),
          const SizedBox(height: 10),
          const Text(
            'Belum ada batasan anggaran',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(
            'Tentukan batas maksimal belanja untuk mencegah pengeluaran berlebih.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: subTextColor),
          ),
          const SizedBox(height: 14),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryBrand,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: onCreateBudget,
            child: const Text(
              'Buat Anggaran Sekarang',
              style: TextStyle(color: Colors.white, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}
