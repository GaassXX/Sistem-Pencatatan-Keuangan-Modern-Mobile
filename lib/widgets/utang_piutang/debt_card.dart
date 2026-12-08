import 'package:flutter/material.dart';

import '../../constants/app_colors.dart';
import '../../models/debt_item.dart';
import '../../utils/category_helper.dart';

/// Deteksi apakah item utang/piutang merupakan cicilan belanja / paylater.
bool isShoppingDebtItem(DebtItem item) {
  final descLower = (item.description ?? '').toLowerCase();
  final nameLower = item.personName.toLowerCase();
  return descLower.contains('beli') ||
      descLower.contains('belanja') ||
      nameLower.contains('paylater') ||
      nameLower.contains('shopee') ||
      nameLower.contains('tokopedia');
}

class DebtCardWidget extends StatelessWidget {
  final DebtItem item;
  final VoidCallback onHistory;
  final VoidCallback onPay;

  const DebtCardWidget({
    super.key,
    required this.item,
    required this.onHistory,
    required this.onPay,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final borderColor =
        isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
    final textColor =
        isDark ? AppColors.textDarkPrimary : AppColors.textPrimary;
    final secondaryText =
        isDark ? AppColors.textDarkSecondary : AppColors.textSecondary;

    final isPaid = item.isPaid;
    final progress = (item.percentPaid / 100).clamp(0.0, 1.0);
    final isShopping = isShoppingDebtItem(item);

    final iconBg = isPaid
        ? (isDark ? const Color(0xFF0F291E) : const Color(0xFFE0E7FF))
        : (isShopping
            ? (isDark ? const Color(0xFF3B2810) : const Color(0xFFFEF3C7))
            : (isDark ? const Color(0xFF1E2436) : const Color(0xFFE0E7FF)));

    final iconColor = isPaid
        ? const Color(0xFF4F46E5)
        : (isShopping ? const Color(0xFFD97706) : const Color(0xFF4F46E5));

    final iconData =
        isShopping ? Icons.shopping_bag_outlined : Icons.person_outline;

    // Tanpa blur shadow berat agar scrolling tetap mulus pada Android < 10.
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: iconBg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(iconData, size: 20, color: iconColor),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.description != null &&
                                item.description!.isNotEmpty
                            ? '${item.personName} – ${item.description}'
                            : item.personName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: textColor,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        item.isDebt
                            ? (isShopping
                                ? 'Paylater & Cicilan Retail'
                                : 'Pinjaman Personal')
                            : 'Piutang / Tagihan',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: secondaryText,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: isPaid
                        ? (isDark
                            ? const Color(0xFF0F3924)
                            : const Color(0xFFD1FAE5))
                        : (isDark
                            ? const Color(0xFF382312)
                            : const Color(0xFFFFF3E0)),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        isPaid ? '✓ ' : '• ',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                          color: isPaid
                              ? const Color(0xFF059669)
                              : const Color(0xFFB45309),
                        ),
                      ),
                      Text(
                        isPaid ? 'Lunas' : 'Belum Lunas',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: isPaid
                              ? const Color(0xFF059669)
                              : const Color(0xFFB45309),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF0F172A)
                    : const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isDark
                      ? const Color(0xFF1E293B)
                      : const Color(0xFFF1F5F9),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Total',
                          style: TextStyle(fontSize: 10.5, color: secondaryText),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          formatRupiahTx(item.amount),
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
                          'Sisa',
                          style: TextStyle(fontSize: 10.5, color: secondaryText),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          isPaid ? 'Rp 0' : formatRupiahTx(item.remainingAmount),
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: isPaid
                                ? const Color(0xFF059669)
                                : (isDark
                                    ? Colors.white
                                    : const Color(0xFF0F172A)),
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
                          'Jatuh Tempo',
                          style: TextStyle(fontSize: 10.5, color: secondaryText),
                        ),
                        const SizedBox(height: 3),
                        Row(
                          children: [
                            Icon(
                              Icons.calendar_today_outlined,
                              size: 11,
                              color: secondaryText,
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                item.formattedDueDate,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: textColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  isPaid ? 'Status Pinjaman' : 'Pelunasan Pokok',
                  style: TextStyle(fontSize: 11, color: secondaryText),
                ),
                Text(
                  isPaid
                      ? '100% Selesai'
                      : (item.installmentsCount > 0
                          ? '${item.installmentsCount}x Angsur (${item.percentPaid.toStringAsFixed(0)}%)'
                          : '${item.percentPaid.toStringAsFixed(0)}% Terbayar'),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: isPaid ? const Color(0xFF059669) : secondaryText,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 5,
                backgroundColor: isDark
                    ? const Color(0xFF334155)
                    : const Color(0xFFE2E8F0),
                valueColor: AlwaysStoppedAnimation<Color>(
                  isPaid
                      ? const Color(0xFF059669)
                      : const Color(0xFF34D399),
                ),
              ),
            ),
            const SizedBox(height: 14),
            if (!isPaid)
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: onHistory,
                      icon: const Icon(Icons.receipt_long_outlined, size: 16),
                      label: Text(
                        item.installmentsCount > 0
                            ? 'Riwayat (${item.installmentsCount})'
                            : 'Riwayat',
                      ),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        foregroundColor: isDark
                            ? Colors.white70
                            : const Color(0xFF475569),
                        side: BorderSide(
                          color: isDark
                              ? const Color(0xFF334155)
                              : const Color(0xFFE2E8F0),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: onPay,
                      icon: const Icon(Icons.payments_outlined, size: 16),
                      label: Text(item.isDebt ? 'Bayar' : 'Terima'),
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        backgroundColor: const Color(0xFF059669),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ),
                ],
              )
            else
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: onHistory,
                  icon: const Icon(Icons.receipt_long_outlined, size: 16),
                  label: Text(
                    'Riwayat Pelunasan (${item.installmentsCount} Transaksi)',
                  ),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    foregroundColor:
                        isDark ? Colors.white70 : const Color(0xFF475569),
                    side: BorderSide(
                      color: isDark
                          ? const Color(0xFF334155)
                          : const Color(0xFFE2E8F0),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
