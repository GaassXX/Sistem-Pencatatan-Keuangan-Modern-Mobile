import 'package:flutter/material.dart';

import '../../constants/app_colors.dart';
import '../../models/debt_item.dart';
import '../../utils/category_helper.dart';
import 'debt_card.dart';

class PaidDebtMiniTile extends StatelessWidget {
  final DebtItem item;
  final VoidCallback onHistory;

  const PaidDebtMiniTile({
    super.key,
    required this.item,
    required this.onHistory,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final borderColor =
        isDark ? const Color(0xFF334155) : const Color(0xFFF1F5F9);
    final textColor =
        isDark ? AppColors.textDarkPrimary : AppColors.textPrimary;
    final secondaryText =
        isDark ? AppColors.textDarkSecondary : AppColors.textSecondary;

    final isShopping = isShoppingDebtItem(item);
    final iconBg = isDark ? const Color(0xFF0F291E) : const Color(0xFFD1FAE5);
    const iconColor = Color(0xFF059669);
    final iconData =
        isShopping ? Icons.shopping_bag_outlined : Icons.person_outline;

    return GestureDetector(
      onTap: onHistory,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(iconData, size: 17, color: iconColor),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.description != null && item.description!.isNotEmpty
                        ? '${item.personName} – ${item.description}'
                        : item.personName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: textColor,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(
                          color: Color(0xFF059669),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                      const Text(
                        'Lunas',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF059669),
                        ),
                      ),
                      if (item.installmentsCount > 0)
                        Text(
                          '  •  ${item.installmentsCount}x angsur',
                          style: TextStyle(
                            fontSize: 10.5,
                            color: secondaryText,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  formatRupiahTx(item.amount),
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: textColor,
                  ),
                ),
                const SizedBox(height: 2),
                const Row(
                  children: [
                    Text(
                      'Riwayat',
                      style: TextStyle(
                        fontSize: 10,
                        color: Color(0xFF5B4DFF),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    SizedBox(width: 2),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 14,
                      color: Color(0xFF5B4DFF),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class PaidDebtAccordion extends StatefulWidget {
  final List<DebtItem> paidItems;
  final void Function(DebtItem) onHistory;
  final String label; // 'utang' atau 'piutang'

  const PaidDebtAccordion({
    super.key,
    required this.paidItems,
    required this.onHistory,
    this.label = 'utang',
  });

  @override
  State<PaidDebtAccordion> createState() => _PaidDebtAccordionState();
}

class _PaidDebtAccordionState extends State<PaidDebtAccordion>
    with SingleTickerProviderStateMixin {
  final ValueNotifier<bool> _isExpanded = ValueNotifier<bool>(false);
  late final AnimationController _controller;
  late final Animation<double> _rotateAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
    );
    _rotateAnimation = Tween<double>(begin: 0.0, end: 0.5).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _isExpanded.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _toggle() {
    final next = !_isExpanded.value;
    _isExpanded.value = next;
    if (next) {
      _controller.forward();
    } else {
      _controller.reverse();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final borderColor =
        isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
    final count = widget.paidItems.length;
    final labelText = widget.label == 'utang' ? 'utang' : 'piutang';

    return Column(
      children: [
        GestureDetector(
          onTap: _toggle,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E293B) : Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: borderColor),
            ),
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: const Color(0xFF059669).withOpacity(0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.check_circle_outline_rounded,
                    size: 18,
                    color: Color(0xFF059669),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: RichText(
                    text: TextSpan(
                      style: TextStyle(
                        fontSize: 13,
                        color: isDark
                            ? AppColors.textDarkPrimary
                            : AppColors.textPrimary,
                      ),
                      children: [
                        const TextSpan(
                          text: 'Selesai & Lunas ',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        TextSpan(
                          text: '($count $labelText)',
                          style: TextStyle(
                            fontWeight: FontWeight.w500,
                            color: isDark
                                ? AppColors.textDarkSecondary
                                : AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                RotationTransition(
                  turns: _rotateAnimation,
                  child: Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 22,
                    color: isDark
                        ? AppColors.textDarkSecondary
                        : AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
        // Hanya render daftar saat dibuka & gunakan ListView.builder (hemat memori Android < 10).
        ValueListenableBuilder<bool>(
          valueListenable: _isExpanded,
          builder: (context, expanded, _) {
            if (!expanded) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.only(top: 8),
              child: ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: widget.paidItems.length,
                itemBuilder: (_, index) {
                  final item = widget.paidItems[index];
                  return PaidDebtMiniTile(
                    item: item,
                    onHistory: () => widget.onHistory(item),
                  );
                },
              ),
            );
          },
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}
