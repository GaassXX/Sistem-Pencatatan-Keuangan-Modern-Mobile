import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../constants/app_colors.dart';

/// Logo FinChat resmi sesuai desain squircle ungu + chat bubble putih
/// Beserta teks 'FinChat' dan subtitle 'Laporan Keuangan'
class FinChatBrandLogo extends StatelessWidget {
  final double iconSize;
  final bool isVertical;
  final bool showSubtitle;

  const FinChatBrandLogo({
    super.key,
    this.iconSize = 56,
    this.isVertical = false,
    this.showSubtitle = true,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? AppColors.textDarkPrimary : AppColors.textPrimary;
    final subColor = isDark ? AppColors.textDarkSecondary : AppColors.textSecondary;

    final logoIcon = Container(
      width: iconSize,
      height: iconSize,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(iconSize * 0.28),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF7417F6).withOpacity(0.35),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(iconSize * 0.28),
        child: Image.asset(
          'assets/icon/app_logo.png',
          width: iconSize,
          height: iconSize,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => Container(
            color: const Color(0xFF7417F6),
            child: Icon(
              Icons.chat_bubble_rounded,
              color: Colors.white,
              size: iconSize * 0.52,
            ),
          ),
        ),
      ),
    );

    final titleBlock = Column(
      crossAxisAlignment:
          isVertical ? CrossAxisAlignment.center : CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'FinChat',
          style: TextStyle(
            fontSize: isVertical ? 26 : 22,
            fontWeight: FontWeight.w900,
            color: textColor,
            letterSpacing: -0.5,
          ),
        ),
        if (showSubtitle) ...[
          const SizedBox(height: 1),
          Text(
            'Laporan Keuangan',
            style: TextStyle(
              fontSize: isVertical ? 13 : 12,
              fontWeight: FontWeight.w600,
              color: subColor,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ],
    );

    if (isVertical) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          logoIcon,
          const SizedBox(height: 14),
          titleBlock,
        ],
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        logoIcon,
        const SizedBox(width: 14),
        titleBlock,
      ],
    );
  }
}

/// Input field terstandarisasi untuk Login & Register dengan warna tema FinChat
class AuthInput extends StatelessWidget {
  final String label;
  final String hint;
  final IconData icon;
  final TextEditingController controller;
  final bool obscureText;
  final Widget? suffixIcon;
  final TextInputType keyboardType;
  final TextInputAction textInputAction;
  final Function(String)? onSubmitted;
  final String? Function(String?)? validator;

  const AuthInput({
    super.key,
    required this.label,
    required this.hint,
    required this.icon,
    required this.controller,
    this.obscureText = false,
    this.suffixIcon,
    this.keyboardType = TextInputType.text,
    this.textInputAction = TextInputAction.next,
    this.onSubmitted,
    this.validator,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.surfaceDark : Colors.white;
    final borderCol = isDark ? AppColors.borderDark : AppColors.borderLight;
    final labelColor = isDark ? AppColors.textDarkPrimary : AppColors.textPrimary;
    final iconColor = isDark ? AppColors.textDarkSecondary : AppColors.textSecondary;
    final hintColor = isDark ? const Color(0xFF64748B) : const Color(0xFF94A3B8);

    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(color: borderCol, width: 1.2),
    );
    final focusBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: const BorderSide(color: Color(0xFF5B4DFF), width: 1.8),
    );
    final errorBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: const BorderSide(color: AppColors.expense, width: 1.2),
    );

    final inputDecoration = InputDecoration(
      hintText: hint,
      filled: true,
      fillColor: bg,
      border: border,
      enabledBorder: border,
      focusedBorder: focusBorder,
      errorBorder: errorBorder,
      focusedErrorBorder: errorBorder,
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      prefixIcon: Padding(
        padding: const EdgeInsets.only(left: 16, right: 12),
        child: Icon(icon, color: iconColor, size: 21),
      ),
      prefixIconConstraints: const BoxConstraints(minWidth: 44),
      suffixIcon: suffixIcon,
      hintStyle: TextStyle(color: hintColor, fontSize: 14),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: labelColor,
          ),
        ),
        const SizedBox(height: 8),
        validator != null
            ? TextFormField(
                controller: controller,
                obscureText: obscureText,
                keyboardType: keyboardType,
                textInputAction: textInputAction,
                onFieldSubmitted: onSubmitted,
                validator: validator,
                style: TextStyle(color: labelColor, fontSize: 15),
                decoration: inputDecoration,
              )
            : TextField(
                controller: controller,
                obscureText: obscureText,
                keyboardType: keyboardType,
                textInputAction: textInputAction,
                onSubmitted: onSubmitted,
                style: TextStyle(color: labelColor, fontSize: 15),
                decoration: inputDecoration,
              ),
      ],
    );
  }
}

/// Tombol utama Auth dengan styling ungu FinChat modern
class AuthButton extends StatelessWidget {
  final String text;
  final bool loading;
  final VoidCallback? onPressed;

  const AuthButton({
    super.key,
    required this.text,
    required this.loading,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 54,
      child: ElevatedButton(
        onPressed: loading ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF5B4DFF), // Ungu FinChat
          foregroundColor: Colors.white,
          elevation: 4,
          shadowColor: const Color(0xFF5B4DFF).withOpacity(0.4),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        child: loading
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: Colors.white,
                ),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    text,
                    style: const TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.3,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.arrow_forward_rounded,
                      size: 16,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

/// Pemisah horizontal bertuliskan "atau" di antara login email & login Google.
class AuthOrDivider extends StatelessWidget {
  final String label;

  const AuthOrDivider({
    super.key,
    this.label = 'atau',
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final lineColor = isDark ? AppColors.borderDark : AppColors.borderLight;
    final textColor =
        isDark ? AppColors.textDarkSecondary : AppColors.textSecondary;

    return Row(
      children: [
        Expanded(child: Divider(color: lineColor, thickness: 1)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: textColor,
            ),
          ),
        ),
        Expanded(child: Divider(color: lineColor, thickness: 1)),
      ],
    );
  }
}

/// Tombol autentikasi Google dengan dukungan Light & Dark Mode.
class GoogleAuthButton extends StatelessWidget {
  final String text;
  final bool loading;
  final bool enabled;
  final VoidCallback? onPressed;

  const GoogleAuthButton({
    super.key,
    required this.text,
    required this.loading,
    this.enabled = true,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? AppColors.surfaceDarkHigh : Colors.white;
    final borderColor = isDark ? AppColors.borderDark : AppColors.borderLight;
    final textColor =
        isDark ? AppColors.textDarkPrimary : AppColors.textPrimary;
    final isInteractive = enabled && !loading && onPressed != null;

    return SizedBox(
      width: double.infinity,
      height: 54,
      child: OutlinedButton(
        onPressed: isInteractive ? onPressed : null,
        style: OutlinedButton.styleFrom(
          backgroundColor: bgColor,
          disabledBackgroundColor: bgColor.withOpacity(0.65),
          foregroundColor: textColor,
          side: BorderSide(color: borderColor, width: 1.2),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          elevation: 0,
        ),
        child: loading
            ? SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: isDark ? Colors.white : const Color(0xFF5B4DFF),
                ),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const SizedBox(
                    width: 20,
                    height: 20,
                    child: CustomPaint(
                      painter: _GoogleLogoPainter(),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    text,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: textColor,
                      letterSpacing: 0.1,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _GoogleLogoPainter extends CustomPainter {
  const _GoogleLogoPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final strokeWidth = size.width * 0.2;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    Paint arcPaint(Color color) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.butt
      ..isAntiAlias = true;

    // Merah (atas)
    canvas.drawArc(
      rect,
      1.15 * math.pi,
      0.65 * math.pi,
      false,
      arcPaint(const Color(0xFFEA4335)),
    );
    // Kuning (kiri)
    canvas.drawArc(
      rect,
      0.82 * math.pi,
      0.36 * math.pi,
      false,
      arcPaint(const Color(0xFFFBBC05)),
    );
    // Hijau (bawah)
    canvas.drawArc(
      rect,
      0.22 * math.pi,
      0.62 * math.pi,
      false,
      arcPaint(const Color(0xFF34A853)),
    );
    // Biru (kanan bawah)
    canvas.drawArc(
      rect,
      -0.06 * math.pi,
      0.30 * math.pi,
      false,
      arcPaint(const Color(0xFF4285F4)),
    );

    // Garis horizontal huruf G (biru)
    final barPaint = Paint()
      ..color = const Color(0xFF4285F4)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.butt
      ..isAntiAlias = true;

    canvas.drawLine(
      Offset(center.dx, center.dy),
      Offset(size.width - strokeWidth * 0.12, center.dy),
      barPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Input kode OTP 6 digit angka yang ringan (1 TextFormField + autofill + paste).
class OtpCodeInput extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final ValueChanged<String>? onSubmitted;
  final String? Function(String?)? validator;

  const OtpCodeInput({
    super.key,
    required this.controller,
    this.label = 'Kode OTP (6 Digit)',
    this.onSubmitted,
    this.validator,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.surfaceDark : Colors.white;
    final borderCol = isDark ? AppColors.borderDark : AppColors.borderLight;
    final labelColor =
        isDark ? AppColors.textDarkPrimary : AppColors.textPrimary;
    final hintColor =
        isDark ? const Color(0xFF64748B) : const Color(0xFF94A3B8);

    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(color: borderCol, width: 1.2),
    );
    final focusBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: const BorderSide(color: Color(0xFF5B4DFF), width: 1.8),
    );
    final errorBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: const BorderSide(color: AppColors.expense, width: 1.2),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: labelColor,
          ),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.done,
          textAlign: TextAlign.center,
          maxLength: 6,
          autofillHints: const [AutofillHints.oneTimeCode],
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(6),
          ],
          onFieldSubmitted: onSubmitted,
          validator: validator ??
              (value) {
                final trimmed = value?.trim() ?? '';
                if (trimmed.isEmpty) {
                  return 'Kode OTP wajib diisi';
                }
                if (trimmed.length != 6) {
                  return 'Masukkan 6 digit angka OTP';
                }
                return null;
              },
          style: TextStyle(
            color: labelColor,
            fontSize: 24,
            fontWeight: FontWeight.w800,
            letterSpacing: 10,
          ),
          decoration: InputDecoration(
            counterText: '',
            hintText: '••••••',
            filled: true,
            fillColor: bg,
            border: border,
            enabledBorder: border,
            focusedBorder: focusBorder,
            errorBorder: errorBorder,
            focusedErrorBorder: errorBorder,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            hintStyle: TextStyle(
              color: hintColor,
              fontSize: 22,
              letterSpacing: 10,
            ),
          ),
        ),
      ],
    );
  }
}

/// Tombol Kirim Ulang OTP dengan hitung mundur berbasis ValueNotifier
/// agar hanya widget kecil ini yang rebuild setiap detik (ringan untuk Android < 10).
class OtpResendCountdown extends StatelessWidget {
  final ValueListenable<int> cooldownSeconds;
  final ValueListenable<bool> resending;
  final VoidCallback onResend;

  const OtpResendCountdown({
    super.key,
    required this.cooldownSeconds,
    required this.resending,
    required this.onResend,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final subTextColor =
        isDark ? AppColors.textDarkSecondary : AppColors.textSecondary;
    const brandColor = Color(0xFF5B4DFF);

    return ValueListenableBuilder<int>(
      valueListenable: cooldownSeconds,
      builder: (context, remaining, _) {
        return ValueListenableBuilder<bool>(
          valueListenable: resending,
          builder: (context, isResending, __) {
            if (isResending) {
              return Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: brandColor,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Mengirim ulang kode OTP...',
                    style: TextStyle(fontSize: 13, color: subTextColor),
                  ),
                ],
              );
            }

            if (remaining > 0) {
              return Text(
                'Kirim ulang kode dalam ${remaining}d',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: subTextColor,
                ),
              );
            }

            return Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 4,
              children: [
                Text(
                  'Belum menerima kode?',
                  style: TextStyle(fontSize: 13, color: subTextColor),
                ),
                TextButton(
                  onPressed: onResend,
                  style: TextButton.styleFrom(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: const Text(
                    'Kirim Ulang Kode',
                    style: TextStyle(
                      color: brandColor,
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
