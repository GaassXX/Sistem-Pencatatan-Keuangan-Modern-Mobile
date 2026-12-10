import 'dart:async';

import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import '../services/api_service.dart';
import '../widgets/auth/auth_widgets.dart';

class ForgotPasswordPage extends StatefulWidget {
  final String initialEmail;

  const ForgotPasswordPage({
    super.key,
    this.initialEmail = '',
  });

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  final _emailFormKey = GlobalKey<FormState>();
  final _resetFormKey = GlobalKey<FormState>();

  late final TextEditingController _emailController;
  final _otpController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  // 0 = Input Email, 1 = Input OTP + Password Baru
  final ValueNotifier<int> _step = ValueNotifier<int>(0);
  final ValueNotifier<bool> _submitting = ValueNotifier<bool>(false);
  final ValueNotifier<bool> _resending = ValueNotifier<bool>(false);
  final ValueNotifier<int> _cooldownSeconds = ValueNotifier<int>(0);
  final ValueNotifier<bool> _obscureNewPassword = ValueNotifier<bool>(true);
  final ValueNotifier<bool> _obscureConfirmPassword = ValueNotifier<bool>(true);

  Timer? _cooldownTimer;

  @override
  void initState() {
    super.initState();
    _emailController = TextEditingController(text: widget.initialEmail);
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _emailController.dispose();
    _otpController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    _step.dispose();
    _submitting.dispose();
    _resending.dispose();
    _cooldownSeconds.dispose();
    _obscureNewPassword.dispose();
    _obscureConfirmPassword.dispose();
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

  void _showMessage(
    String message, {
    bool isError = false,
    bool isSuccess = false,
  }) {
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

  Future<void> _sendResetOtp() async {
    if (_submitting.value || _resending.value) return;
    if (!_emailFormKey.currentState!.validate()) return;

    final email = _emailController.text.trim();
    _submitting.value = true;
    try {
      final res = await ApiService.forgotPassword(email);
      final data = res['data'];
      final cooldown = data is Map && data['cooldown_seconds'] is int
          ? data['cooldown_seconds'] as int
          : 60;

      _otpController.clear();
      _step.value = 1;
      _startCooldown(cooldown);
      _showMessage(
        res['message']?.toString() ??
            'Kode OTP reset password telah dikirim ke email Anda.',
        isSuccess: true,
      );
    } catch (e) {
      _showMessage(
        e.toString().replaceFirst('Exception: ', ''),
        isError: true,
      );
    } finally {
      if (mounted) {
        _submitting.value = false;
      }
    }
  }

  Future<void> _resendResetOtp() async {
    if (_submitting.value || _resending.value || _cooldownSeconds.value > 0) {
      return;
    }

    final email = _emailController.text.trim();
    _resending.value = true;
    try {
      final res = await ApiService.resendOtp(email, 'reset_password');
      final data = res['data'];
      final cooldown = data is Map && data['cooldown_seconds'] is int
          ? data['cooldown_seconds'] as int
          : 60;
      _startCooldown(cooldown);
      _showMessage(
        res['message']?.toString() ??
            'Kode OTP baru telah dikirim ke email Anda.',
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

  Future<void> _submitResetPassword() async {
    if (_submitting.value || _resending.value) return;
    if (!_resetFormKey.currentState!.validate()) return;

    _submitting.value = true;
    try {
      final res = await ApiService.resetPassword(
        _emailController.text.trim(),
        _otpController.text.trim(),
        _newPasswordController.text,
      );

      if (!mounted) return;

      _showMessage(
        res['message']?.toString() ??
            'Password berhasil diperbarui. Silakan masuk dengan password baru Anda.',
        isSuccess: true,
      );
      Navigator.pop(context, true);
    } catch (e) {
      _showMessage(
        e.toString().replaceFirst('Exception: ', ''),
        isError: true,
      );
    } finally {
      if (mounted) {
        _submitting.value = false;
      }
    }
  }

  Widget _buildStepIndicator(int currentStep, bool isDark) {
    const brandColor = Color(0xFF5B4DFF);
    final inactiveBg =
        isDark ? AppColors.surfaceDarkHigh : const Color(0xFFE2E8F0);
    final inactiveText =
        isDark ? AppColors.textDarkSecondary : AppColors.textSecondary;

    Widget chip(int index, String title) {
      final active = currentStep >= index;
      return Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
          decoration: BoxDecoration(
            color: active
                ? brandColor.withOpacity(isDark ? 0.24 : 0.12)
                : inactiveBg.withOpacity(0.6),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: active ? brandColor : Colors.transparent,
              width: 1.1,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircleAvatar(
                radius: 10,
                backgroundColor: active ? brandColor : inactiveText,
                child: Text(
                  '${index + 1}',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  title,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: active
                        ? (isDark ? AppColors.textDarkPrimary : brandColor)
                        : inactiveText,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Row(
      children: [
        chip(0, 'Kirim OTP'),
        const SizedBox(width: 10),
        chip(1, 'Password Baru'),
      ],
    );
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
            onTap: () {
              if (_step.value == 1 && !_submitting.value) {
                _step.value = 0;
              } else {
                Navigator.pop(context);
              }
            },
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
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          child: ValueListenableBuilder<int>(
            valueListenable: _step,
            builder: (context, currentStep, _) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const FinChatBrandLogo(
                    iconSize: 48,
                    isVertical: false,
                    showSubtitle: true,
                  ),
                  const SizedBox(height: 18),
                  Text(
                    currentStep == 0
                        ? 'Lupa Password?'
                        : 'Atur Ulang Password',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      color: textColor,
                      letterSpacing: -0.4,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    currentStep == 0
                        ? 'Masukkan alamat email akun FinChat Anda. Kami akan mengirimkan kode OTP 6 digit untuk mereset password.'
                        : 'Masukkan kode OTP 6 digit yang dikirim ke ${_emailController.text.trim()} beserta password baru Anda.',
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.45,
                      color: subTextColor,
                    ),
                  ),
                  const SizedBox(height: 18),
                  _buildStepIndicator(currentStep, isDark),
                  const SizedBox(height: 20),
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
                    child: currentStep == 0
                        ? Form(
                            key: _emailFormKey,
                            child: Column(
                              children: [
                                AuthInput(
                                  label: 'Email Terdaftar',
                                  hint: 'nama@email.com',
                                  icon: Icons.mail_outline_rounded,
                                  controller: _emailController,
                                  keyboardType: TextInputType.emailAddress,
                                  textInputAction: TextInputAction.done,
                                  onSubmitted: (_) => _sendResetOtp(),
                                  validator: (value) {
                                    final v = value?.trim() ?? '';
                                    if (v.isEmpty) {
                                      return 'Email wajib diisi';
                                    }
                                    if (!v.contains('@') || !v.contains('.')) {
                                      return 'Format email tidak valid';
                                    }
                                    return null;
                                  },
                                ),
                                const SizedBox(height: 22),
                                ValueListenableBuilder<bool>(
                                  valueListenable: _submitting,
                                  builder: (context, isSubmitting, _) {
                                    return AuthButton(
                                      text: 'Kirim Kode OTP',
                                      loading: isSubmitting,
                                      onPressed:
                                          isSubmitting ? null : _sendResetOtp,
                                    );
                                  },
                                ),
                              ],
                            ),
                          )
                        : Form(
                            key: _resetFormKey,
                            child: Column(
                              children: [
                                OtpCodeInput(
                                  controller: _otpController,
                                ),
                                const SizedBox(height: 16),
                                ValueListenableBuilder<bool>(
                                  valueListenable: _obscureNewPassword,
                                  builder: (context, obscure, _) {
                                    return AuthInput(
                                      label: 'Password Baru',
                                      hint: 'Minimal 6 karakter',
                                      icon: Icons.lock_outline_rounded,
                                      controller: _newPasswordController,
                                      obscureText: obscure,
                                      suffixIcon: IconButton(
                                        onPressed: () =>
                                            _obscureNewPassword.value = !obscure,
                                        icon: Icon(
                                          obscure
                                              ? Icons.visibility_outlined
                                              : Icons.visibility_off_outlined,
                                          size: 20,
                                          color: subTextColor,
                                        ),
                                      ),
                                      validator: (value) {
                                        if (value == null || value.isEmpty) {
                                          return 'Password baru wajib diisi';
                                        }
                                        if (value.length < 6) {
                                          return 'Password baru minimal 6 karakter';
                                        }
                                        return null;
                                      },
                                    );
                                  },
                                ),
                                const SizedBox(height: 16),
                                ValueListenableBuilder<bool>(
                                  valueListenable: _obscureConfirmPassword,
                                  builder: (context, obscure, _) {
                                    return AuthInput(
                                      label: 'Konfirmasi Password Baru',
                                      hint: 'Ulangi password baru',
                                      icon: Icons.lock_reset_rounded,
                                      controller: _confirmPasswordController,
                                      obscureText: obscure,
                                      textInputAction: TextInputAction.done,
                                      onSubmitted: (_) => _submitResetPassword(),
                                      suffixIcon: IconButton(
                                        onPressed: () =>
                                            _obscureConfirmPassword.value =
                                                !obscure,
                                        icon: Icon(
                                          obscure
                                              ? Icons.visibility_outlined
                                              : Icons.visibility_off_outlined,
                                          size: 20,
                                          color: subTextColor,
                                        ),
                                      ),
                                      validator: (value) {
                                        if (value == null || value.isEmpty) {
                                          return 'Konfirmasi password wajib diisi';
                                        }
                                        if (value !=
                                            _newPasswordController.text) {
                                          return 'Konfirmasi password tidak cocok';
                                        }
                                        return null;
                                      },
                                    );
                                  },
                                ),
                                const SizedBox(height: 22),
                                ValueListenableBuilder<bool>(
                                  valueListenable: _submitting,
                                  builder: (context, isSubmitting, _) {
                                    return ValueListenableBuilder<bool>(
                                      valueListenable: _resending,
                                      builder: (context, isResending, __) {
                                        return AuthButton(
                                          text: 'Simpan Password Baru',
                                          loading: isSubmitting,
                                          onPressed:
                                              (isSubmitting || isResending)
                                                  ? null
                                                  : _submitResetPassword,
                                        );
                                      },
                                    );
                                  },
                                ),
                                const SizedBox(height: 16),
                                OtpResendCountdown(
                                  cooldownSeconds: _cooldownSeconds,
                                  resending: _resending,
                                  onResend: _resendResetOtp,
                                ),
                                const SizedBox(height: 8),
                                TextButton(
                                  onPressed: () {
                                    if (!_submitting.value && !_resending.value) {
                                      _step.value = 0;
                                    }
                                  },
                                  style: TextButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    minimumSize: Size.zero,
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                                  child: const Text(
                                    'Ganti alamat email',
                                    style: TextStyle(
                                      color: brandColor,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
