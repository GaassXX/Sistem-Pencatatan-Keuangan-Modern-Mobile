import 'package:flutter/material.dart';

import '../../constants/app_colors.dart';
import '../../main.dart';

class ThemePickerSheet extends StatelessWidget {
  final bool isDarkMode;
  final Color primaryText;
  final Color secondaryText;
  final Color softLime;
  final Color limeColor;

  const ThemePickerSheet({
    super.key,
    required this.isDarkMode,
    required this.primaryText,
    required this.secondaryText,
    required this.softLime,
    required this.limeColor,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ValueListenableBuilder<ThemeMode>(
        valueListenable: themeNotifier,
        builder: (context, mode, _) {
          final isDark = mode == ThemeMode.dark;
          return Padding(
            padding: const EdgeInsets.fromLTRB(24, 18, 24, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 45,
                    height: 5,
                    decoration: BoxDecoration(
                      color: secondaryText.withOpacity(0.3),
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  'Tampilan',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: primaryText,
                  ),
                ),
                const SizedBox(height: 16),
                _ThemeOptionTile(
                  icon: Icons.light_mode_outlined,
                  title: 'Terang',
                  selected: !isDark,
                  isDarkMode: isDarkMode,
                  softLime: softLime,
                  limeColor: limeColor,
                  primaryText: primaryText,
                  onTap: () {
                    themeNotifier.value = ThemeMode.light;
                    Navigator.pop(context);
                  },
                ),
                const SizedBox(height: 10),
                _ThemeOptionTile(
                  icon: Icons.dark_mode_outlined,
                  title: 'Gelap',
                  selected: isDark,
                  isDarkMode: isDarkMode,
                  softLime: softLime,
                  limeColor: limeColor,
                  primaryText: primaryText,
                  onTap: () {
                    themeNotifier.value = ThemeMode.dark;
                    Navigator.pop(context);
                  },
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _ThemeOptionTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final bool selected;
  final bool isDarkMode;
  final Color softLime;
  final Color limeColor;
  final Color primaryText;
  final VoidCallback onTap;

  const _ThemeOptionTile({
    required this.icon,
    required this.title,
    required this.selected,
    required this.isDarkMode,
    required this.softLime,
    required this.limeColor,
    required this.primaryText,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
        decoration: BoxDecoration(
          color: selected
              ? softLime
              : (isDarkMode
                  ? AppColors.surfaceDarkHigh
                  : const Color(0xFFF1F5F9)),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          children: [
            Icon(icon, color: primaryText),
            const SizedBox(width: 15),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  color: primaryText,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (selected) Icon(Icons.check_circle_rounded, color: limeColor),
          ],
        ),
      ),
    );
  }
}
