import 'package:flutter/material.dart';

import '../../constants/app_colors.dart';

class ChatScanSourceSheet extends StatelessWidget {
  static const Color _primaryBrand = Color(0xFF5B4DFF);

  final bool isDark;
  final VoidCallback onPickCamera;
  final VoidCallback onPickGallery;

  const ChatScanSourceSheet({
    super.key,
    required this.isDark,
    required this.onPickCamera,
    required this.onPickGallery,
  });

  @override
  Widget build(BuildContext context) {
    final primaryText =
        isDark ? AppColors.textDarkPrimary : AppColors.textPrimary;
    final secondaryText =
        isDark ? AppColors.textDarkSecondary : AppColors.textSecondary;
    final tileBg = isDark ? AppColors.bgDark : const Color(0xFFF8FAFC);
    final borderColor = isDark ? AppColors.borderDark : AppColors.borderLight;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4.5,
                decoration: BoxDecoration(
                  color: secondaryText.withOpacity(0.35),
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'Scan Struk & Bukti Transaksi',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: primaryText,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Pilih sumber gambar untuk dipindai otomatis dengan OCR',
              style: TextStyle(
                fontSize: 12.5,
                color: secondaryText,
              ),
            ),
            const SizedBox(height: 16),
            _SourceOptionTile(
              icon: Icons.camera_alt_rounded,
              iconBg: const Color(0xFFEEF2FF),
              iconColor: _primaryBrand,
              title: 'Kamera',
              subtitle: 'Foto langsung struk belanja kertas',
              tileBg: tileBg,
              borderColor: borderColor,
              primaryText: primaryText,
              secondaryText: secondaryText,
              onTap: onPickCamera,
            ),
            const SizedBox(height: 10),
            _SourceOptionTile(
              icon: Icons.photo_library_rounded,
              iconBg: const Color(0xFFD1FAE5),
              iconColor: const Color(0xFF047857),
              title: 'Pilih dari Galeri',
              subtitle: 'Pilih bukti transfer bank, QRIS, atau e-wallet',
              tileBg: tileBg,
              borderColor: borderColor,
              primaryText: primaryText,
              secondaryText: secondaryText,
              onTap: onPickGallery,
            ),
          ],
        ),
      ),
    );
  }
}

class _SourceOptionTile extends StatelessWidget {
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String title;
  final String subtitle;
  final Color tileBg;
  final Color borderColor;
  final Color primaryText;
  final Color secondaryText;
  final VoidCallback onTap;

  const _SourceOptionTile({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.tileBg,
    required this.borderColor,
    required this.primaryText,
    required this.secondaryText,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: BoxDecoration(
          color: tileBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: iconColor, size: 21),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: primaryText,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: secondaryText,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              color: secondaryText,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}
