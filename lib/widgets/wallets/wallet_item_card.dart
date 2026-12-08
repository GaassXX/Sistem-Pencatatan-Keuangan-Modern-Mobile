import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../constants/app_colors.dart';
import '../../models/wallet.dart';
import '../../utils/format_helper.dart';

class WalletItemCard extends StatelessWidget {
  final Wallet wallet;
  final bool isArchived;
  final bool isDarkMode;
  final ValueListenable<bool> hideBalanceListenable;
  final VoidCallback onMutations;
  final VoidCallback onAdjustBalance;
  final VoidCallback onEdit;
  final VoidCallback onArchive;

  const WalletItemCard({
    super.key,
    required this.wallet,
    this.isArchived = false,
    required this.isDarkMode,
    required this.hideBalanceListenable,
    required this.onMutations,
    required this.onAdjustBalance,
    required this.onEdit,
    required this.onArchive,
  });

  @override
  Widget build(BuildContext context) {
    final cardBg = isDarkMode ? AppColors.surfaceDark : Colors.white;
    final borderColor =
        isDarkMode ? AppColors.borderDark : const Color(0xFFE2E8F0);
    final textColor =
        isDarkMode ? AppColors.textDarkPrimary : const Color(0xFF1E293B);
    final subtextColor =
        isDarkMode ? AppColors.textDarkSecondary : const Color(0xFF64748B);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onMutations,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: wallet.parsedColor.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    wallet.iconData,
                    color: wallet.parsedColor,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        wallet.name,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: textColor,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        wallet.typeLabel,
                        style: TextStyle(fontSize: 11, color: subtextColor),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    ValueListenableBuilder<bool>(
                      valueListenable: hideBalanceListenable,
                      builder: (_, hideBalance, __) {
                        return Text(
                          hideBalance
                              ? '••••••'
                              : formatRupiah(wallet.currentBalance),
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: wallet.currentBalance < 0
                                ? const Color(0xFFEF4444)
                                : textColor,
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Ketuk utk mutasi',
                      style: TextStyle(fontSize: 10, color: subtextColor),
                    ),
                  ],
                ),
                PopupMenuButton<String>(
                  color: cardBg,
                  icon: Icon(
                    Icons.more_vert_rounded,
                    size: 18,
                    color: subtextColor,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  onSelected: (val) {
                    if (val == 'adjust') {
                      onAdjustBalance();
                    } else if (val == 'edit') {
                      onEdit();
                    } else if (val == 'archive') {
                      onArchive();
                    } else if (val == 'mutations') {
                      onMutations();
                    }
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      value: 'mutations',
                      child: Row(
                        children: [
                          const Icon(
                            Icons.receipt_long_rounded,
                            size: 18,
                            color: Color(0xFF4F46E5),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            'Lihat Mutasi',
                            style: TextStyle(fontSize: 13, color: textColor),
                          ),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: 'adjust',
                      child: Row(
                        children: [
                          const Icon(
                            Icons.tune_rounded,
                            size: 18,
                            color: Color(0xFF10B981),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            'Sesuaikan Saldo',
                            style: TextStyle(fontSize: 13, color: textColor),
                          ),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: 'edit',
                      child: Row(
                        children: [
                          const Icon(
                            Icons.edit_outlined,
                            size: 18,
                            color: Color(0xFF3B82F6),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            'Edit Dompet',
                            style: TextStyle(fontSize: 13, color: textColor),
                          ),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: 'archive',
                      child: Row(
                        children: [
                          Icon(
                            isArchived
                                ? Icons.unarchive_outlined
                                : Icons.archive_outlined,
                            size: 18,
                            color: isArchived
                                ? const Color(0xFF10B981)
                                : const Color(0xFFEF4444),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            isArchived
                                ? 'Pulihkan Dompet'
                                : 'Arsipkan Dompet',
                            style: TextStyle(
                              fontSize: 13,
                              color: isArchived
                                  ? const Color(0xFF10B981)
                                  : const Color(0xFFEF4444),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
