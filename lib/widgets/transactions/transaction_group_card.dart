import 'package:flutter/material.dart';

import '../../constants/app_colors.dart';
import '../../utils/category_helper.dart';
import '../../utils/date_helper.dart';

/// Model grup transaksi per tanggal.
class TransactionDateGroup {
  final String dateKey;
  final String label;
  final double netAmount;
  final List<dynamic> items;

  const TransactionDateGroup({
    required this.dateKey,
    required this.label,
    required this.netAmount,
    required this.items,
  });
}

/// Kartu grup transaksi untuk 1 tanggal dengan header tipis + daftar baris ramping
/// dipisahkan `Divider` halus (tanpa shadow berat demi performa Android < 10).
class TransactionGroupCard extends StatelessWidget {
  final TransactionDateGroup group;
  final void Function(dynamic item) onTapItem;

  const TransactionGroupCard({
    super.key,
    required this.group,
    required this.onTapItem,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final borderColor = isDark ? AppColors.borderDark : AppColors.borderLight;
    final labelColor =
        isDark ? AppColors.textDarkSecondary : AppColors.textSecondary;

    final net = group.netAmount;
    final Color netColor;
    final String netText;
    if (net > 0) {
      netColor = isDark ? const Color(0xFF34D399) : const Color(0xFF059669);
      netText = '+${formatRupiahTx(net)}';
    } else if (net < 0) {
      netColor = isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626);
      netText = '-${formatRupiahTx(net.abs())}';
    } else {
      netColor = labelColor;
      netText = formatRupiahTx(0);
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Header Tanggal Tipis ─────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 2, 4, 6),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    group.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: labelColor,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  netText,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: netColor,
                  ),
                ),
              ],
            ),
          ),

          // ── Satu Kartu Grup untuk Semua Transaksi di Tanggal Ini ──
          DecoratedBox(
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: const BorderRadius.all(Radius.circular(16)),
              border: Border.all(color: borderColor),
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.all(Radius.circular(15)),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (int i = 0; i < group.items.length; i++) ...[
                    if (i > 0)
                      Divider(
                        height: 1,
                        thickness: 1,
                        indent: 60,
                        endIndent: 14,
                        color: borderColor,
                      ),
                    TransactionCompactRow(
                      item: group.items[i],
                      isDark: isDark,
                      onTap: () => onTapItem(group.items[i]),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Baris transaksi ramping di dalam kartu grup tanggal (6–8 baris muat di 1 layar).
class TransactionCompactRow extends StatelessWidget {
  final dynamic item;
  final bool isDark;
  final VoidCallback onTap;

  const TransactionCompactRow({
    super.key,
    required this.item,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isIncome = item['type'] == 'income';
    final cat = categoryName(item);
    final description = item['description']?.toString().trim();
    final title = (description != null && description.isNotEmpty)
        ? description
        : cat;
    final amountText = formatRupiahTx(item['amount']);
    final walletRaw = item['wallet_name']?.toString().trim();
    final walletLabel = (walletRaw != null && walletRaw.isNotEmpty)
        ? walletRaw
        : paymentMethodName(item['payment_source'] ?? item['source'] ?? '');
    final timeText = formatTime(item['created_at']);
    final viaChat = item['via_chat'] == true ||
        item['source'] == 'chat' ||
        item['input_method'] == 'chat';

    final catColor = categoryColor(cat);
    final iconBg = isDark
        ? catColor.withOpacity(0.16)
        : catColor.withOpacity(0.10);
    final titleColor =
        isDark ? AppColors.textDarkPrimary : AppColors.textPrimary;
    final mutedColor =
        isDark ? AppColors.textDarkSecondary : AppColors.textSecondary;
    final amountColor = isIncome
        ? (isDark ? const Color(0xFF34D399) : const Color(0xFF059669))
        : (isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626));

    final subtitleText =
        walletLabel.isNotEmpty && walletLabel != '-'
            ? '$cat · $walletLabel'
            : cat;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              // ── Ikon Kategori Ringkas ───────────────────────
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: const BorderRadius.all(Radius.circular(10)),
                ),
                child: Icon(
                  categoryIcon(cat),
                  size: 18,
                  color: catColor,
                ),
              ),
              const SizedBox(width: 12),

              // ── Deskripsi & Metadata (Kategori · Dompet) ────
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: titleColor,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        if (viaChat) ...[
                          Icon(
                            Icons.smart_toy_outlined,
                            size: 11,
                            color: isDark
                                ? const Color(0xFFA5B4FC)
                                : AppColors.primaryBrand,
                          ),
                          const SizedBox(width: 4),
                        ],
                        Expanded(
                          child: Text(
                            subtitleText,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: mutedColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 10),

              // ── Nominal & Jam ───────────────────────────────
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    isIncome ? '+$amountText' : '-$amountText',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: amountColor,
                    ),
                  ),
                  if (timeText.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      timeText,
                      style: TextStyle(
                        fontSize: 10.5,
                        color: mutedColor.withOpacity(0.8),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
