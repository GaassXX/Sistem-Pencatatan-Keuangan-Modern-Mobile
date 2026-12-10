import 'dart:async';

import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import '../services/api_service.dart';
import '../widgets/auth/auth_widgets.dart';
import 'home_page.dart';

class VerifyEmailPage extends StatefulWidget {
  final String email;
  final int initialCooldownSeconds;

  const VerifyEmailPage({
    super.key,
    required this.email,
    this.initialCooldownSeconds = 60,
  });

  @override
  State<VerifyEmailPage> createState() => _VerifyEmailPageState();
}

class _VerifyEmailPageState extends State<VerifyEmailPage> {
  final _formKey = GlobalKey<FormState>();
  final _otpController = TextEditingController();

  final ValueNotifier<bool> _verifying = ValueNotifier<bool>(false);
  final ValueNotifier<bool> _resending = ValueNotifier<bool>(false);
  late final ValueNotifier<int> _cooldownSeconds;

  Timer? _cooldownTimer;

  @override
  void initState() {
    super.initState();
    _cooldownSeconds = ValueNotifier<int>(
      widget.initialCooldownSeconds > 0 ? widget.initialCooldownSeconds : 0,
    );
    if (_cooldownSeconds.value > 0) {
      _startCooldown(_cooldownSeconds.value);
    }
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _otpController.dispose();
    _verifying.dispose();
    _resending.dispose();
    _cooldownSeconds.dispose();
    super.dispose();
  }

  void _startCooldown(int seconds) {
    _cooldownTimer?.cancel();
    _cooldownSeconds.value = seconds;
    if (seconds <= 0) return;

    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_cooldownSeconds.value <= 1) {
        timer.cancel();
        _cooldownSeconds.value = 0;
      } else {
        _cooldownSeconds.value = _cooldownSeconds.value - 1;
      }
    });
  }

  void _showMessage(String message, {bool isError = false, bool isSuccess = false}) {
    if (!mounted) return;
    Color? bgColor;
    if (isError) {
      bgColor = AppColors.expense;
    } else if (isSuccess) {
      bgColor = AppColors.income;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: bgColor,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  Future<void> _verifyOtp() async {
    if (_verifying.value || _resending.value) return;
    if (!_formKey.currentState!.validate()) return;

    _verifying.value = true;
    try {
      await ApiService.verifyEmail(widget.email, _otpController.text.trim());

      if (!mounted) return;

      _showMessage(
        'Email berhasil diverifikasi! Selamat datang di FinChat.',
        isSuccess: true,
      );
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const HomePage()),
        (route) => false,
      );
    } catch (e) {
      _showMessage(
        e.toString().replaceFirst('Exception: ', ''),
        isError: true,
      );
    } finally {
      if (mounted) {
        _verifying.value = false;
      }
    }
  }

  Future<void> _resendOtp() async {
    if (_verifying.value || _resending.value || _cooldownSeconds.value > 0) {
      return;
    }

    _resending.value = true;
    try {
      final res = await ApiService.resendOtp(widget.email, 'register_verify');
      final data = res['data'];
      final cooldown = data is Map && data['cooldown_seconds'] is int
          ? data['cooldown_seconds'] as int
          : 60;
      _startCooldown(cooldown);
      _showMessage(
        res['message']?.toString() ?? 'Kode OTP baru telah dikirim ke email Anda.',
        isSuccess: true,
      );
    } catch (e) {
      _showMessage(
        e.toString().replaceFirst('Exception: ', ''),
        isError: true,
      );
    } finally {
      if (mounted) {
        _resending.value = false;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? AppColors.bgDark : const Color(0xFFF8FAFC);
    final cardBg = isDark ? AppColors.surfaceDark : Colors.white;
    final textColor =
        isDark ? AppColors.textDarkPrimary : AppColors.textPrimary;
    final subTextColor =
        isDark ? AppColors.textDarkSecondary : AppColors.textSecondary;
    const brandColor = Color(0xFF5B4DFF);

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: Padding(
          padding: const EdgeInsets.only(left: 16, top: 8, bottom: 8),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => Navigator.pop(context),
            child: Container(
              decoration: BoxDecoration(
                color: isDark
                    ? AppColors.surfaceDarkHigh
                    : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.arrow_back_ios_new_rounded,
                size: 16,
                color: textColor,
              ),
            ),
          ),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      color: brandColor.withOpacity(isDark ? 0.18 : 0.1),
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: const Icon(
                      Icons.mark_email_read_outlined,
                      size: 36,
                      color: brandColor,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'Verifikasi Email Anda',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 23,
                      fontWeight: FontWeight.w900,
                      color: textColor,
                      letterSpacing: -0.4,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Masukkan kode OTP 6 digit yang telah dikirim ke alamat email berikut:',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.45,
                      color: subTextColor,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: isDark
                          ? AppColors.surfaceDarkHigh
                          : const Color(0xFFEEF2FF),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      widget.email,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: isDark
                            ? AppColors.textDarkPrimary
                            : const Color(0xFF3730A3),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Container(
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color:
                            isDark ? AppColors.borderDark : AppColors.borderLight,
                        width: 1.2,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(isDark ? 0.2 : 0.04),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        OtpCodeInput(
                          controller: _otpController,
                          onSubmitted: (_) => _verifyOtp(),
                        ),
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            'Kode berlaku selama 10 menit. Periksa juga folder Spam bila belum masuk.',
                            style: TextStyle(
                              fontSize: 11.5,
                              height: 1.4,
                              color: subTextColor,
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        ValueListenableBuilder<bool>(
                          valueListenable: _verifying,
                          builder: (context, isVerifying, _) {
                            return ValueListenableBuilder<bool>(
                              valueListenable: _resending,
                              builder: (context, isResending, __) {
                                return AuthButton(
                                  text: 'Verifikasi',
                                  loading: isVerifying,
                                  onPressed: (isVerifying || isResending)
                                      ? null
                                      : _verifyOtp,
                                );
                              },
                            );
                          },
                        ),
                        const SizedBox(height: 18),
                        OtpResendCountdown(
                          cooldownSeconds: _cooldownSeconds,
                          resending: _resending,
                          onResend: _resendOtp,
                        ),
                      ],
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
