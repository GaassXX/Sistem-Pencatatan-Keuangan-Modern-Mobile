import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../constants/app_colors.dart';
import '../../services/api_service.dart';

enum _PasswordChangeMode {
  oldPassword,
  emailOtp,
}

class _PasswordNotice {
  final String message;
  final bool isError;

  const _PasswordNotice({
    required this.message,
    required this.isError,
  });
}

class ChangePasswordSheet extends StatefulWidget {
  final String userEmail;
  final bool isDarkMode;
  final Color softLime;
  final Color primaryText;
  final Color secondaryText;

  const ChangePasswordSheet({
    super.key,
    required this.userEmail,
    required this.isDarkMode,
    required this.softLime,
    required this.primaryText,
    required this.secondaryText,
  });

  @override
  State<ChangePasswordSheet> createState() => _ChangePasswordSheetState();
}

class _ChangePasswordSheetState extends State<ChangePasswordSheet> {
  final TextEditingController _oldPasswordController = TextEditingController();
  final TextEditingController _newPasswordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();
  final TextEditingController _otpController = TextEditingController();

  final ValueNotifier<_PasswordChangeMode> _mode =
      ValueNotifier<_PasswordChangeMode>(_PasswordChangeMode.oldPassword);
  final ValueNotifier<bool> _obscureOld = ValueNotifier<bool>(true);
  final ValueNotifier<bool> _obscureNew = ValueNotifier<bool>(true);
  final ValueNotifier<bool> _obscureConfirm = ValueNotifier<bool>(true);
  final ValueNotifier<bool> _isSubmitting = ValueNotifier<bool>(false);
  final ValueNotifier<bool> _isSendingOtp = ValueNotifier<bool>(false);
  final ValueNotifier<bool> _otpSent = ValueNotifier<bool>(false);
  final ValueNotifier<int> _cooldownSeconds = ValueNotifier<int>(0);
  final ValueNotifier<_PasswordNotice?> _notice =
      ValueNotifier<_PasswordNotice?>(null);

  Timer? _cooldownTimer;

  String get _cleanEmail {
    final trimmed = widget.userEmail.trim();
    if (trimmed.isEmpty || trimmed == '-') return '';
    return trimmed;
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _oldPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    _otpController.dispose();
    _mode.dispose();
    _obscureOld.dispose();
    _obscureNew.dispose();
    _obscureConfirm.dispose();
    _isSubmitting.dispose();
    _isSendingOtp.dispose();
    _otpSent.dispose();
    _cooldownSeconds.dispose();
    _notice.dispose();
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

  void _setNotice(String message, {required bool isError}) {
    _notice.value = _PasswordNotice(message: message, isError: isError);
  }

  void _switchMode(_PasswordChangeMode nextMode) {
    if (_mode.value == nextMode || _isSubmitting.value) return;
    _notice.value = null;
    _mode.value = nextMode;
  }

  Future<void> _sendOtp() async {
    if (_isSendingOtp.value || _isSubmitting.value || _cooldownSeconds.value > 0) {
      return;
    }

    final email = _cleanEmail;
    if (email.isEmpty) {
      _setNotice(
        'Email akun belum tersedia. Muat ulang halaman Profil terlebih dahulu.',
        isError: true,
      );
      return;
    }

    _notice.value = null;
    _isSendingOtp.value = true;
    try {
      final res = await ApiService.forgotPassword(email);
      if (!mounted) return;

      final data = res['data'];
      final cooldown = data is Map && data['cooldown_seconds'] is int
          ? data['cooldown_seconds'] as int
          : 60;

      _otpSent.value = true;
      _startCooldown(cooldown);
      _setNotice(
        res['message']?.toString() ??
            'Kode OTP 6 digit telah dikirim ke $email.',
        isError: false,
      );
    } catch (e) {
      if (!mounted) return;
      _setNotice(
        e.toString().replaceFirst('Exception: ', ''),
        isError: true,
      );
    } finally {
      if (mounted) {
        _isSendingOtp.value = false;
      }
    }
  }

  Future<void> _submit() async {
    if (_isSubmitting.value || _isSendingOtp.value) return;

    final newPassword = _newPasswordController.text;
    final confirmPassword = _confirmPasswordController.text;

    if (newPassword.isEmpty) {
      _setNotice('Kata sandi baru wajib diisi.', isError: true);
      return;
    }
    if (newPassword.length < 6) {
      _setNotice('Kata sandi baru minimal 6 karakter.', isError: true);
      return;
    }
    if (confirmPassword.isEmpty) {
      _setNotice('Konfirmasi kata sandi baru wajib diisi.', isError: true);
      return;
    }
    if (newPassword != confirmPassword) {
      _setNotice('Konfirmasi kata sandi baru tidak cocok.', isError: true);
      return;
    }

    if (_mode.value == _PasswordChangeMode.oldPassword) {
      final oldPassword = _oldPasswordController.text;
      if (oldPassword.isEmpty) {
        _setNotice('Kata sandi lama wajib diisi.', isError: true);
        return;
      }

      _notice.value = null;
      _isSubmitting.value = true;
      try {
        final res = await ApiService.changePassword(
          currentPassword: oldPassword,
          newPassword: newPassword,
          newPasswordConfirmation: confirmPassword,
        );
        if (!mounted) return;
        Navigator.pop(
          context,
          res['message']?.toString() ?? 'Kata sandi berhasil diperbarui!',
        );
      } catch (e) {
        if (!mounted) return;
        _isSubmitting.value = false;
        _setNotice(
          e.toString().replaceFirst('Exception: ', ''),
          isError: true,
        );
      }
    } else {
      final email = _cleanEmail;
      if (email.isEmpty) {
        _setNotice(
          'Email akun belum tersedia. Muat ulang halaman Profil terlebih dahulu.',
          isError: true,
        );
        return;
      }

      final otpCode = _otpController.text.trim();
      if (otpCode.length != 6) {
        _setNotice('Masukkan 6 digit kode OTP dari email Anda.', isError: true);
        return;
      }

      _notice.value = null;
      _isSubmitting.value = true;
      try {
        final res = await ApiService.resetPassword(email, otpCode, newPassword);
        if (!mounted) return;
        Navigator.pop(
          context,
          res['message']?.toString() ?? 'Kata sandi berhasil diperbarui!',
        );
      } catch (e) {
        if (!mounted) return;
        _isSubmitting.value = false;
        _setNotice(
          e.toString().replaceFirst('Exception: ', ''),
          isError: true,
        );
      }
    }
  }

  InputDecoration _fieldDecoration({
    required String hint,
    required IconData prefixIcon,
    Widget? suffixIcon,
    bool isOtp = false,
  }) {
    return InputDecoration(
      counterText: isOtp ? '' : null,
      hintText: hint,
      hintStyle: TextStyle(
        color: widget.secondaryText.withOpacity(0.65),
        fontSize: 13,
        letterSpacing: 0,
        fontWeight: FontWeight.w500,
      ),
      filled: true,
      fillColor:
          widget.isDarkMode ? AppColors.surfaceDarkHigh : const Color(0xFFF1F5F9),
      prefixIcon: Icon(prefixIcon, size: 19, color: widget.secondaryText),
      prefixIconConstraints: const BoxConstraints(minWidth: 42),
      suffixIcon: suffixIcon,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFF4F46E5), width: 1.5),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
    );
  }

  Widget _buildModeSwitcher(_PasswordChangeMode currentMode) {
    final trackBg =
        widget.isDarkMode ? AppColors.surfaceDarkHigh : const Color(0xFFF1F5F9);
    const activeBg = Color(0xFF4F46E5);

    Widget tabButton({
      required _PasswordChangeMode mode,
      required IconData icon,
      required String label,
    }) {
      final selected = currentMode == mode;
      return Expanded(
        child: GestureDetector(
          onTap: () => _switchMode(mode),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
            decoration: BoxDecoration(
              color: selected ? activeBg : Colors.transparent,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 16,
                  color: selected ? Colors.white : widget.secondaryText,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: selected ? Colors.white : widget.secondaryText,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: trackBg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          tabButton(
            mode: _PasswordChangeMode.oldPassword,
            icon: Icons.key_outlined,
            label: 'Sandi Lama',
          ),
          const SizedBox(width: 4),
          tabButton(
            mode: _PasswordChangeMode.emailOtp,
            icon: Icons.mark_email_read_outlined,
            label: 'OTP Email',
          ),
        ],
      ),
    );
  }

  Widget _buildPasswordField({
    required String label,
    required String hint,
    required IconData icon,
    required TextEditingController controller,
    required ValueNotifier<bool> obscureNotifier,
    TextInputAction textInputAction = TextInputAction.next,
    ValueChanged<String>? onSubmitted,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: widget.primaryText,
          ),
        ),
        const SizedBox(height: 6),
        ValueListenableBuilder<bool>(
          valueListenable: obscureNotifier,
          builder: (_, obscure, __) {
            return TextField(
              controller: controller,
              obscureText: obscure,
              textInputAction: textInputAction,
              onSubmitted: onSubmitted,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: widget.primaryText,
              ),
              decoration: _fieldDecoration(
                hint: hint,
                prefixIcon: icon,
                suffixIcon: IconButton(
                  icon: Icon(
                    obscure
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    size: 19,
                    color: widget.secondaryText,
                  ),
                  onPressed: () => obscureNotifier.value = !obscure,
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildOtpModeHeader() {
    final email = _cleanEmail;
    final boxBg = widget.isDarkMode
        ? const Color(0xFF312E81).withOpacity(0.25)
        : const Color(0xFFEEF2FF);
    final borderCol = widget.isDarkMode
        ? const Color(0xFF4F46E5).withOpacity(0.55)
        : const Color(0xFFC7D2FE);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: boxBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderCol),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.mail_outline_rounded,
                size: 17,
                color: widget.isDarkMode
                    ? const Color(0xFFA5B4FC)
                    : AppColors.primaryBrand,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  email.isNotEmpty ? email : 'Email akun belum tersedia',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: widget.primaryText,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            'Untuk pengguna yang lupa sandi lama atau masuk menggunakan Google.',
            style: TextStyle(
              fontSize: 11.5,
              height: 1.35,
              color: widget.secondaryText,
            ),
          ),
          const SizedBox(height: 10),
          ValueListenableBuilder<int>(
            valueListenable: _cooldownSeconds,
            builder: (_, cooldown, __) {
              return ValueListenableBuilder<bool>(
                valueListenable: _isSendingOtp,
                builder: (_, sendingOtp, ___) {
                  return ValueListenableBuilder<bool>(
                    valueListenable: _otpSent,
                    builder: (_, otpSent, ____) {
                      final disabled =
                          email.isEmpty || sendingOtp || cooldown > 0;
                      final label = sendingOtp
                          ? 'Mengirim OTP...'
                          : cooldown > 0
                              ? 'Kirim Ulang (${cooldown}d)'
                              : (otpSent
                                  ? 'Kirim Ulang Kode OTP'
                                  : 'Kirim Kode OTP');

                      return SizedBox(
                        width: double.infinity,
                        height: 40,
                        child: OutlinedButton.icon(
                          onPressed: disabled ? null : _sendOtp,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: widget.isDarkMode
                                ? const Color(0xFFA5B4FC)
                                : AppColors.primaryBrand,
                            side: BorderSide(color: borderCol),
                            backgroundColor: widget.isDarkMode
                                ? AppColors.surfaceDark
                                : Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          icon: sendingOtp
                              ? const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: AppColors.primaryBrand,
                                  ),
                                )
                              : const Icon(Icons.send_rounded, size: 15),
                          label: Text(
                            label,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      );
                    },
                  );
                },
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildInlineNotice() {
    return ValueListenableBuilder<_PasswordNotice?>(
      valueListenable: _notice,
      builder: (_, notice, __) {
        if (notice == null) return const SizedBox.shrink();

        final color =
            notice.isError ? Colors.redAccent : const Color(0xFF10B981);
        final textColor = notice.isError
            ? (widget.isDarkMode ? const Color(0xFFFCA5A5) : Colors.red.shade800)
            : (widget.isDarkMode
                ? const Color(0xFF6EE7B7)
                : const Color(0xFF065F46));

        return Padding(
          padding: const EdgeInsets.only(top: 14),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: color.withOpacity(widget.isDarkMode ? 0.18 : 0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: color.withOpacity(0.35)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  notice.isError
                      ? Icons.error_outline_rounded
                      : Icons.check_circle_outline_rounded,
                  size: 17,
                  color: color,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    notice.message,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.35,
                      fontWeight: FontWeight.w600,
                      color: textColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(22, 16, 22, bottomInset + 24),
      child: SingleChildScrollView(
        child: ValueListenableBuilder<_PasswordChangeMode>(
          valueListenable: _mode,
          builder: (_, currentMode, __) {
            final isOtpMode = currentMode == _PasswordChangeMode.emailOtp;

            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 45,
                    height: 5,
                    decoration: BoxDecoration(
                      color: widget.secondaryText.withOpacity(0.3),
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: widget.softLime,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        Icons.lock_outline_rounded,
                        color: widget.isDarkMode
                            ? const Color(0xFFA5B4FC)
                            : AppColors.primaryBrand,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Ubah Kata Sandi',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: widget.primaryText,
                            ),
                          ),
                          Text(
                            'Pilih verifikasi sandi lama atau OTP email',
                            style: TextStyle(
                              fontSize: 12,
                              color: widget.secondaryText,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                _buildModeSwitcher(currentMode),
                const SizedBox(height: 18),
                if (!isOtpMode) ...[
                  _buildPasswordField(
                    label: 'Kata Sandi Lama',
                    hint: 'Masukkan kata sandi lama',
                    icon: Icons.lock_open_rounded,
                    controller: _oldPasswordController,
                    obscureNotifier: _obscureOld,
                  ),
                  const SizedBox(height: 14),
                ] else ...[
                  _buildOtpModeHeader(),
                  const SizedBox(height: 14),
                  Text(
                    'Kode OTP (6 Digit)',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: widget.primaryText,
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _otpController,
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.next,
                    maxLength: 6,
                    autofillHints: const [AutofillHints.oneTimeCode],
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(6),
                    ],
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 4,
                      color: widget.primaryText,
                    ),
                    decoration: _fieldDecoration(
                      hint: 'Masukkan 6 digit OTP',
                      prefixIcon: Icons.pin_outlined,
                      isOtp: true,
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                _buildPasswordField(
                  label: 'Kata Sandi Baru',
                  hint: 'Minimal 6 karakter',
                  icon: Icons.lock_outline_rounded,
                  controller: _newPasswordController,
                  obscureNotifier: _obscureNew,
                ),
                const SizedBox(height: 14),
                _buildPasswordField(
                  label: 'Konfirmasi Kata Sandi Baru',
                  hint: 'Ulangi kata sandi baru',
                  icon: Icons.lock_reset_rounded,
                  controller: _confirmPasswordController,
                  obscureNotifier: _obscureConfirm,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _submit(),
                ),
                if (!isOtpMode) ...[
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () =>
                          _switchMode(_PasswordChangeMode.emailOtp),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 4,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: Text(
                        'Lupa sandi / akun Google? Pakai OTP Email',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: widget.isDarkMode
                              ? const Color(0xFFA5B4FC)
                              : AppColors.primaryBrand,
                        ),
                      ),
                    ),
                  ),
                ],
                _buildInlineNotice(),
                const SizedBox(height: 20),
                ValueListenableBuilder<bool>(
                  valueListenable: _isSubmitting,
                  builder: (_, submitting, ___) {
                    return SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton(
                        onPressed: submitting ? null : _submit,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF4F46E5),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          elevation: 0,
                        ),
                        child: submitting
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.2,
                                  color: Colors.white,
                                ),
                              )
                            : Text(
                                isOtpMode
                                    ? 'Verifikasi & Ubah Sandi'
                                    : 'Simpan Kata Sandi',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                  color: Colors.white,
                                ),
                              ),
                      ),
                    );
                  },
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
