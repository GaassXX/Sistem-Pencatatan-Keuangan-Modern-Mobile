import 'package:flutter/material.dart';

import '../../constants/app_colors.dart';

/// Baris info tipis di atas daftar transaksi (menggantikan toggle ganda 7 Hari | 1 Bulan).
class TransactionListInfoBar extends StatelessWidget {
  final int shownCount;
  final int totalCount;
  final bool hasSecondaryFilter;
  final VoidCallback? onResetSecondaryFilters;

  const TransactionListInfoBar({
    super.key,
    required this.shownCount,
    required this.totalCount,
    required this.hasSecondaryFilter,
    this.onResetSecondaryFilters,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final mutedColor =
        isDark ? AppColors.textDarkSecondary : AppColors.textSecondary;

    final String summaryText;
    if (totalCount == 0) {
      summaryText = hasSecondaryFilter
          ? '0 transaksi ditemukan'
          : 'Belum ada transaksi pada periode ini';
    } else if (shownCount < totalCount) {
      summaryText = 'Menampilkan $shownCount dari $totalCount transaksi';
    } else if (hasSecondaryFilter) {
      summaryText = '$totalCount transaksi ditemukan';
    } else {
      summaryText = '$totalCount transaksi';
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
      child: Row(
        children: [
          Expanded(
            child: Text(
              summaryText,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: mutedColor,
              ),
            ),
          ),
          if (hasSecondaryFilter && onResetSecondaryFilters != null)
            GestureDetector(
              onTap: onResetSecondaryFilters,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                child: Text(
                  'Reset filter',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: isDark
                        ? const Color(0xFF818CF8)
                        : AppColors.primaryBrand,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Tombol pagination ringan di paling bawah daftar transaksi.
class TransactionLoadMoreButton extends StatelessWidget {
  final int remainingCount;
  final int batchSize;
  final VoidCallback onLoadMore;

  const TransactionLoadMoreButton({
    super.key,
    required this.remainingCount,
    required this.batchSize,
    required this.onLoadMore,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final label = remainingCount > batchSize
        ? 'Muat $batchSize lagi (tersisa $remainingCount transaksi)'
        : 'Muat $remainingCount lagi';

    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 8),
      child: Center(
        child: OutlinedButton.icon(
          onPressed: onLoadMore,
          icon: const Icon(Icons.expand_more_rounded, size: 18),
          label: Text(
            label,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          style: OutlinedButton.styleFrom(
            foregroundColor:
                isDark ? const Color(0xFF818CF8) : AppColors.primaryBrand,
            side: BorderSide(
              color: isDark ? AppColors.borderDark : AppColors.borderLight,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.all(Radius.circular(12)),
            ),
          ),
        ),
      ),
    );
  }
}
