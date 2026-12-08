import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../constants/app_colors.dart';

class ChatWelcomeBubble extends StatelessWidget {
  static const Color _primaryBrand = Color(0xFF5B4DFF);

  final ValueListenable<String> userNameListenable;
  final bool isDark;
  final ValueChanged<String> onSelectQuickTemplate;

  const ChatWelcomeBubble({
    super.key,
    required this.userNameListenable,
    required this.isDark,
    required this.onSelectQuickTemplate,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.surfaceDark : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? AppColors.borderDark : AppColors.borderLight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ValueListenableBuilder<String>(
            valueListenable: userNameListenable,
            builder: (_, userName, __) {
              return RichText(
                text: TextSpan(
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.45,
                    color: isDark
                        ? AppColors.textDarkPrimary
                        : AppColors.textPrimary,
                  ),
                  children: [
                    const TextSpan(text: 'Halo '),
                    TextSpan(
                      text: '$userName! 👋 ',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: _primaryBrand,
                      ),
                    ),
                    const TextSpan(
                      text:
                          'Ketik transaksi harianmu dengan bahasa santai, atau tap template kilat di bawah:',
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 14),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _QuickTemplateCard(
                  icon: Icons.restaurant_rounded,
                  iconBg: const Color(0xFFFFEDD5),
                  iconColor: const Color(0xFFC2410C),
                  title: 'Makan',
                  amount: '15rb',
                  isDark: isDark,
                  onTap: () => onSelectQuickTemplate('Makan siang 15rb'),
                ),
                const SizedBox(width: 8),
                _QuickTemplateCard(
                  icon: Icons.directions_car_rounded,
                  iconBg: const Color(0xFFFFE4E6),
                  iconColor: const Color(0xFFBE123C),
                  title: 'Bensin',
                  amount: '50rb',
                  isDark: isDark,
                  onTap: () => onSelectQuickTemplate('Bensin motor 50rb'),
                ),
                const SizedBox(width: 8),
                _QuickTemplateCard(
                  icon: Icons.payments_rounded,
                  iconBg: const Color(0xFFFEF3C7),
                  iconColor: const Color(0xFFB45309),
                  title: 'Gaji',
                  amount: '5jt',
                  isDark: isDark,
                  onTap: () => onSelectQuickTemplate('Gaji bulanan 5jt'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickTemplateCard extends StatelessWidget {
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String title;
  final String amount;
  final VoidCallback onTap;
  final bool isDark;

  const _QuickTemplateCard({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.title,
    required this.amount,
    required this.onTap,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E293B) : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, size: 16, color: iconColor),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.bold,
                    color: isDark
                        ? AppColors.textDarkPrimary
                        : AppColors.textPrimary,
                  ),
                ),
                Text(
                  amount,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: isDark
                        ? AppColors.textDarkSecondary
                        : const Color(0xFF64748B),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
