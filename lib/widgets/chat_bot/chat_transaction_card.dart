import 'package:flutter/material.dart';

import '../../constants/app_colors.dart';
import '../../models/chat_message.dart';
import '../../utils/category_helper.dart';

class ChatTransactionCard extends StatelessWidget {
  final ChatMessage message;
  final bool isDark;
  final VoidCallback onEdit;
  final VoidCallback onCancel;

  const ChatTransactionCard({
    super.key,
    required this.message,
    required this.isDark,
    required this.onEdit,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final data = message.transactionData!;
    final isIncome = data['type'] == 'income';
    final amountFormatted =
        data['formatted_amount']?.toString() ?? formatRupiahTx(data['amount']);
    final category = data['category']?.toString() ?? 'Lainnya';
    final description = data['description']?.toString() ?? '-';
    final source =
        data['source_label']?.toString() ?? paymentMethodName(data['source']);
    final isCancelled = message.isCancelled;

    // RepaintBoundary mengisolasi kartu pratinjau transaksi agar scroll riwayat chat tetap 60 FPS.
    return RepaintBoundary(
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isDark ? AppColors.surfaceDark : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isCancelled
                ? Colors.grey.shade400
                : (isDark ? AppColors.borderDark : AppColors.borderLight),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: isCancelled
                        ? Colors.grey.shade200
                        : const Color(0xFFD1FAE5),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        isCancelled
                            ? Icons.cancel_outlined
                            : Icons.check_circle_outline_rounded,
                        size: 13,
                        color:
                            isCancelled ? Colors.grey : const Color(0xFF047857),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        isCancelled ? 'Dibatalkan' : 'Transaksi Tercatat!',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: isCancelled
                              ? Colors.grey
                              : const Color(0xFF047857),
                        ),
                      ),
                    ],
                  ),
                ),
                const Text(
                  'Otomatisasi NLP',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF94A3B8),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF0F172A)
                    : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF1E293B)
                          : categoryBackground(category),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      categoryIcon(category),
                      size: 20,
                      color: isDark
                          ? AppColors.accentDark
                          : categoryIconColor(category),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          category,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: isDark
                                ? AppColors.textDarkPrimary
                                : AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${isIncome ? 'Pemasukan' : 'Pengeluaran'} • $description',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '${isIncome ? '+' : '-'}$amountFormatted',
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: isIncome
                              ? const Color(0xFF10B981)
                              : (isDark
                                  ? AppColors.textDarkPrimary
                                  : const Color(0xFF0F172A)),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        source.isNotEmpty ? source : 'Dompet Utama',
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (!isCancelled) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        backgroundColor: isDark
                            ? const Color(0xFF1E293B)
                            : const Color(0xFFF1F5F9),
                        side: BorderSide(
                          color: isDark
                              ? const Color(0xFF334155)
                              : const Color(0xFFE2E8F0),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 8),
                      ),
                      onPressed: onEdit,
                      icon: const Icon(
                        Icons.edit_outlined,
                        size: 14,
                        color: Color(0xFF4F46E5),
                      ),
                      label: const Text(
                        'Ubah',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF4F46E5),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        backgroundColor: const Color(0xFFFFE4E6),
                        side: const BorderSide(color: Color(0xFFFECDD3)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 8),
                      ),
                      onPressed: onCancel,
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        size: 14,
                        color: Color(0xFFBE123C),
                      ),
                      label: const Text(
                        'Batalkan',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFFBE123C),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
