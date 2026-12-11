import 'package:flutter/material.dart';

import '../../utils/category_helper.dart';
import '../../utils/date_helper.dart';

/// Kartu satu item transaksi — Modern FinChat Design (konsisten di Beranda & Transaksi).
class TransactionCard extends StatelessWidget {
  final dynamic item;
  final VoidCallback onTap;
  final String? rightSubLabel;
  final bool showInputMethodBadge;

  const TransactionCard({
    super.key,
    required this.item,
    required this.onTap,
    this.rightSubLabel,
    this.showInputMethodBadge = true,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isIncome = item['type'] == 'income';
    final cat = categoryName(item);
    final description = item['description']?.toString() ?? '-';
    final amount = formatRupiahTx(item['amount']);
    final walletLabel = (item['wallet_name']?.toString().isNotEmpty == true)
        ? item['wallet_name'].toString()
        : paymentMethodName(item['payment_source'] ?? item['source'] ?? '');
    final timeOrDate = rightSubLabel ?? formatTime(item['created_at']);

    // Apakah dicatat via ChatBot
    final viaChat = item['via_chat'] == true ||
        item['source'] == 'chat' ||
        item['input_method'] == 'chat';

    final color = categoryColorForItem(item);
    final catIcon = categoryIconForItem(item);
    final bgIcon = isDark ? const Color(0xFF0F172A) : color.withOpacity(0.10);
    const incomeColor = Color(0xFF10B981);
    const expenseColor = Color(0xFFEF4444);
    final typeColor = isIncome ? incomeColor : expenseColor;
    final mutedColor =
        isDark ? const Color(0xFF64748B) : const Color(0xFF94A3B8);

    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.16 : 0.035),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(15),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Aksen garis tipe di kiri
                  Container(
                    width: 4,
                    color: typeColor.withOpacity(0.85),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
                      child: Row(
                        children: [
                          // ── Icon Kategori + Badge Arah ──────────
                          Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  color: bgIcon,
                                  borderRadius: BorderRadius.circular(13),
                                ),
                                child: Icon(
                                  catIcon,
                                  size: 21,
                                  color: color,
                                ),
                              ),
                              Positioned(
                                right: -3,
                                bottom: -3,
                                child: Container(
                                  padding: const EdgeInsets.all(2.5),
                                  decoration: BoxDecoration(
                                    color: typeColor,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: theme.colorScheme.surface,
                                      width: 1.5,
                                    ),
                                  ),
                                  child: Icon(
                                    isIncome
                                        ? Icons.south_west_rounded
                                        : Icons.north_east_rounded,
                                    size: 9,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(width: 12),

                          // ── Nama, Kategori, Dompet & Badge Input ─
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  description,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: theme.colorScheme.onSurface,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Row(
                                  children: [
                                    Flexible(
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 7, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: color.withOpacity(
                                              isDark ? 0.18 : 0.10),
                                          borderRadius:
                                              BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          cat,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w600,
                                            color: color,
                                          ),
                                        ),
                                      ),
                                    ),
                                    if (walletLabel.isNotEmpty) ...[
                                      const SizedBox(width: 6),
                                      Flexible(
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              Icons
                                                  .account_balance_wallet_outlined,
                                              size: 11,
                                              color: theme.colorScheme.onSurface
                                                  .withOpacity(0.5),
                                            ),
                                            const SizedBox(width: 3),
                                            Flexible(
                                              child: Text(
                                                walletLabel,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 10.5,
                                                  fontWeight: FontWeight.w500,
                                                  color: theme
                                                      .colorScheme.onSurface
                                                      .withOpacity(0.58),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                if (showInputMethodBadge) ...[
                                  const SizedBox(height: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 7, vertical: 2.5),
                                    decoration: BoxDecoration(
                                      color: viaChat
                                          ? (isDark
                                              ? const Color(0xFF312E81)
                                                  .withOpacity(0.45)
                                              : const Color(0xFFEEF2FF))
                                          : (isDark
                                              ? const Color(0xFF1E293B)
                                              : const Color(0xFFF8FAFC)),
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(
                                        color: viaChat
                                            ? const Color(0xFFC7D2FE)
                                                .withOpacity(
                                                    isDark ? 0.4 : 1.0)
                                            : (isDark
                                                ? const Color(0xFF334155)
                                                : const Color(0xFFE2E8F0)),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          viaChat
                                              ? Icons.smart_toy_outlined
                                              : Icons.edit_note_rounded,
                                          size: 10,
                                          color: viaChat
                                              ? (isDark
                                                  ? const Color(0xFFA5B4FC)
                                                  : const Color(0xFF4F46E5))
                                              : mutedColor,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          viaChat
                                              ? 'Auto-catat via Chat'
                                              : 'Pencatatan Manual',
                                          style: TextStyle(
                                            fontSize: 9.5,
                                            fontWeight: FontWeight.w600,
                                            color: viaChat
                                                ? (isDark
                                                    ? const Color(0xFFA5B4FC)
                                                    : const Color(0xFF4F46E5))
                                                : mutedColor,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),

                          const SizedBox(width: 10),

                          // ── Pill Nominal & Jam/Tanggal ──────────
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 3.5),
                                decoration: BoxDecoration(
                                  color: typeColor
                                      .withOpacity(isDark ? 0.16 : 0.09),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  isIncome ? '+$amount' : '-$amount',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
                                    color: typeColor,
                                  ),
                                ),
                              ),
                              if (timeOrDate.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  timeOrDate,
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    color: theme.colorScheme.onSurface
                                        .withOpacity(.48),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
