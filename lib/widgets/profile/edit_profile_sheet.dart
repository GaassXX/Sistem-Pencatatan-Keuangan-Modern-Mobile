import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../constants/app_colors.dart';
import '../../models/user.dart';
import '../../services/api_service.dart';

class _InlineNotice {
  final String message;
  final bool isError;

  const _InlineNotice({
    required this.message,
    required this.isError,
  });
}

class EditProfileSheet extends StatefulWidget {
  final User user;
  final bool isDarkMode;
  final Color softLime;
  final Color primaryText;
  final Color secondaryText;
  final Future<String?> Function()? onChangePhoto;
  final Future<bool> Function()? onDeletePhoto;

  const EditProfileSheet({
    super.key,
    required this.user,
    required this.isDarkMode,
    required this.softLime,
    required this.primaryText,
    required this.secondaryText,
    this.onChangePhoto,
    this.onDeletePhoto,
  });

  @override
  State<EditProfileSheet> createState() => _EditProfileSheetState();
}

class _EditProfileSheetState extends State<EditProfileSheet> {
  late final TextEditingController _nameController;
  late final TextEditingController _emailController;
  final TextEditingController _otpController = TextEditingController();

  late final String _originalEmail;
  late final ValueNotifier<String?> _avatarUrl;
  final ValueNotifier<bool> _isUpdatingPhoto = ValueNotifier<bool>(false);
  final ValueNotifier<bool> _isEmailChanged = ValueNotifier<bool>(false);
  final ValueNotifier<String?> _otpSentForEmail = ValueNotifier<String?>(null);
  final ValueNotifier<bool> _isSendingOtp = ValueNotifier<bool>(false);
  final ValueNotifier<int> _cooldownSeconds = ValueNotifier<int>(0);
  final ValueNotifier<bool> _isSaving = ValueNotifier<bool>(false);
  final ValueNotifier<_InlineNotice?> _notice =
      ValueNotifier<_InlineNotice?>(null);

  Timer? _cooldownTimer;

  static String _cleanInitial(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty || trimmed == '-') return '';
    return trimmed;
  }

  static bool _isValidEmail(String email) {
    if (email.isEmpty || email.contains(' ')) return false;
    final parts = email.split('@');
    if (parts.length != 2) return false;
    final local = parts[0];
    final domain = parts[1];
    return local.isNotEmpty &&
        domain.contains('.') &&
        !domain.startsWith('.') &&
        !domain.endsWith('.');
  }

  @override
  void initState() {
    super.initState();
    final initialName = _cleanInitial(widget.user.name);
    final initialEmail = _cleanInitial(widget.user.email);
    _originalEmail = initialEmail.toLowerCase();

    _nameController = TextEditingController(text: initialName);
    _emailController = TextEditingController(text: initialEmail);
    _avatarUrl = ValueNotifier<String?>(
      (widget.user.avatarUrl != null && widget.user.avatarUrl!.isNotEmpty)
          ? widget.user.avatarUrl
          : null,
    );

    _emailController.addListener(_onEmailChanged);
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _emailController.removeListener(_onEmailChanged);
    _nameController.dispose();
    _emailController.dispose();
    _otpController.dispose();
    _avatarUrl.dispose();
    _isUpdatingPhoto.dispose();
    _isEmailChanged.dispose();
    _otpSentForEmail.dispose();
    _isSendingOtp.dispose();
    _cooldownSeconds.dispose();
    _isSaving.dispose();
    _notice.dispose();
    super.dispose();
  }

  void _onEmailChanged() {
    final normalized = _emailController.text.trim().toLowerCase();
    final changed = normalized.isNotEmpty && normalized != _originalEmail;
    if (_isEmailChanged.value != changed) {
      _isEmailChanged.value = changed;
    }

    if (_otpSentForEmail.value != null &&
        _otpSentForEmail.value != normalized) {
      _otpSentForEmail.value = null;
      _otpController.clear();
    }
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
    _notice.value = _InlineNotice(message: message, isError: isError);
  }

  Future<void> _handleChangePhoto() async {
    if (widget.onChangePhoto == null || _isUpdatingPhoto.value) return;
    _isUpdatingPhoto.value = true;
    try {
      final newAvatarUrl = await widget.onChangePhoto!.call();
      if (!mounted) return;
      if (newAvatarUrl != null) {
        _avatarUrl.value = newAvatarUrl.isNotEmpty ? newAvatarUrl : null;
        _setNotice('Foto profil berhasil diperbarui.', isError: false);
      }
    } finally {
      if (mounted) {
        _isUpdatingPhoto.value = false;
      }
    }
  }

  Future<void> _handleDeletePhoto() async {
    if (widget.onDeletePhoto == null || _isUpdatingPhoto.value) return;
    _isUpdatingPhoto.value = true;
    try {
      final deleted = await widget.onDeletePhoto!.call();
      if (!mounted) return;
      if (deleted) {
        _avatarUrl.value = null;
        _setNotice('Foto profil berhasil dihapus.', isError: false);
      }
    } finally {
      if (mounted) {
        _isUpdatingPhoto.value = false;
      }
    }
  }

  Future<void> _sendEmailChangeOtp() async {
    if (_isSendingOtp.value || _isSaving.value || _cooldownSeconds.value > 0) {
      return;
    }

    final email = _emailController.text.trim();
    final emailNorm = email.toLowerCase();

    if (!_isValidEmail(emailNorm)) {
      _setNotice('Masukkan format alamat email baru yang valid.', isError: true);
      return;
    }

    if (emailNorm == _originalEmail) {
      _setNotice('Email baru sama dengan email Anda saat ini.', isError: true);
      return;
    }

    _notice.value = null;
    _isSendingOtp.value = true;
    try {
      final res = await ApiService.requestEmailChangeOtp(emailNorm);
      if (!mounted) return;

      final data = res['data'];
      final cooldown = data is Map && data['cooldown_seconds'] is int
          ? data['cooldown_seconds'] as int
          : 60;

      _otpSentForEmail.value = emailNorm;
      _otpController.clear();
      _startCooldown(cooldown);
      _setNotice(
        res['message']?.toString() ??
            'Kode OTP 6 digit telah dikirim ke $emailNorm.',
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
    if (_isSaving.value || _isSendingOtp.value) return;

    final name = _nameController.text.trim();
    final email = _emailController.text.trim();
    final emailNorm = email.toLowerCase();

    if (name.isEmpty) {
      _setNotice('Nama lengkap wajib diisi.', isError: true);
      return;
    }
    if (email.isEmpty || !_isValidEmail(emailNorm)) {
      _setNotice('Masukkan format alamat email yang valid.', isError: true);
      return;
    }

    final emailChanged = emailNorm != _originalEmail;
    if (emailChanged && _otpSentForEmail.value != emailNorm) {
      await _sendEmailChangeOtp();
      return;
    }

    String? emailOtp;
    if (emailChanged) {
      final otp = _otpController.text.trim();
      if (otp.length != 6) {
        _setNotice(
          'Masukkan 6 digit kode OTP yang dikirim ke email baru Anda.',
          isError: true,
        );
        return;
      }
      emailOtp = otp;
    }

    _notice.value = null;
    _isSaving.value = true;
    try {
      final res = await ApiService.updateProfile(
        name: name,
        email: email,
        emailOtp: emailOtp,
      );

      if (!mounted) return;
      final updatedUser = User.fromJson(
        Map<String, dynamic>.from((res['data'] as Map?) ?? {}),
      );
      Navigator.pop(context, updatedUser);
    } catch (e) {
      if (!mounted) return;
      _isSaving.value = false;
      _setNotice(
        e.toString().replaceFirst('Exception: ', ''),
        isError: true,
      );
    }
  }

  InputDecoration _fieldDecoration({
    required String hint,
    required IconData prefixIcon,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(
        color: widget.secondaryText.withOpacity(0.65),
        fontSize: 13,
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

  Widget _buildPhotoSection(BuildContext context) {
    final avatarBg =
        widget.isDarkMode ? const Color(0xFF312E81) : const Color(0xFFEEF2FF);
    final avatarIcon =
        widget.isDarkMode ? const Color(0xFFA5B4FC) : AppColors.primaryBrand;
    final boxBg =
        widget.isDarkMode ? AppColors.surfaceDarkHigh : const Color(0xFFF8FAFC);
    final boxBorder =
        widget.isDarkMode ? AppColors.borderDark : AppColors.borderLight;
    final avatarCacheSize =
        (56 * MediaQuery.devicePixelRatioOf(context)).round().clamp(112, 224);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: boxBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: boxBorder),
      ),
      child: ValueListenableBuilder<String?>(
        valueListenable: _avatarUrl,
        builder: (_, avatarUrl, __) {
          final hasAvatar = avatarUrl != null && avatarUrl.isNotEmpty;

          return ValueListenableBuilder<bool>(
            valueListenable: _isUpdatingPhoto,
            builder: (_, updatingPhoto, ___) {
              return Row(
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: avatarBg,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: hasAvatar
                          ? Image.network(
                              ApiService.getFullAvatarUrl(avatarUrl),
                              fit: BoxFit.cover,
                              cacheWidth: avatarCacheSize,
                              cacheHeight: avatarCacheSize,
                              errorBuilder: (_, __, ___) => Icon(
                                Icons.person_rounded,
                                size: 30,
                                color: avatarIcon,
                              ),
                            )
                          : Icon(
                              Icons.person_rounded,
                              size: 30,
                              color: avatarIcon,
                            ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Foto Profil',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: widget.primaryText,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            OutlinedButton.icon(
                              onPressed: (widget.onChangePhoto == null ||
                                      updatingPhoto)
                                  ? null
                                  : _handleChangePhoto,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: widget.isDarkMode
                                    ? const Color(0xFFA5B4FC)
                                    : AppColors.primaryBrand,
                                side: BorderSide(
                                  color: widget.isDarkMode
                                      ? const Color(0xFF4F46E5)
                                      : const Color(0xFFC7D2FE),
                                ),
                                backgroundColor: widget.isDarkMode
                                    ? const Color(0xFF312E81).withOpacity(0.35)
                                    : const Color(0xFFEEF2FF),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              icon: const Icon(
                                Icons.camera_alt_outlined,
                                size: 15,
                              ),
                              label: Text(
                                updatingPhoto ? 'Memproses...' : 'Ganti Foto',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            if (hasAvatar && widget.onDeletePhoto != null)
                              OutlinedButton.icon(
                                onPressed:
                                    updatingPhoto ? null : _handleDeletePhoto,
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: Colors.redAccent,
                                  side: BorderSide(
                                    color: Colors.redAccent.withOpacity(0.45),
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  minimumSize: Size.zero,
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                                icon: const Icon(
                                  Icons.delete_outline_rounded,
                                  size: 15,
                                ),
                                label: const Text(
                                  'Hapus',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildVerificationBadge() {
    if (_originalEmail.isEmpty) {
      return const SizedBox.shrink();
    }

    final isVerified = widget.user.isVerified;
    final bgColor = isVerified
        ? const Color(0xFF10B981).withOpacity(widget.isDarkMode ? 0.2 : 0.12)
        : const Color(0xFFF59E0B).withOpacity(widget.isDarkMode ? 0.2 : 0.14);
    final fgColor = isVerified
        ? (widget.isDarkMode
            ? const Color(0xFF34D399)
            : const Color(0xFF047857))
        : (widget.isDarkMode
            ? const Color(0xFFFBBF24)
            : const Color(0xFFB45309));

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isVerified ? Icons.verified_rounded : Icons.info_outline_rounded,
            size: 13,
            color: fgColor,
          ),
          const SizedBox(width: 4),
          Text(
            isVerified ? 'Terverifikasi' : 'Belum Terverifikasi',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: fgColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmailChangeOtpSection() {
    final containerBg = widget.isDarkMode
        ? const Color(0xFF312E81).withOpacity(0.25)
        : const Color(0xFFEEF2FF);
    final borderCol = widget.isDarkMode
        ? const Color(0xFF4F46E5).withOpacity(0.55)
        : const Color(0xFFC7D2FE);

    return ValueListenableBuilder<bool>(
      valueListenable: _isEmailChanged,
      builder: (_, emailChanged, __) {
        if (!emailChanged) return const SizedBox.shrink();

        return Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: containerBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: borderCol),
            ),
            child: ValueListenableBuilder<String?>(
              valueListenable: _otpSentForEmail,
              builder: (_, sentEmail, ___) {
                final currentNorm = _emailController.text.trim().toLowerCase();
                final otpReady = sentEmail == currentNorm;

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.mark_email_unread_outlined,
                          size: 18,
                          color: widget.isDarkMode
                              ? const Color(0xFFA5B4FC)
                              : AppColors.primaryBrand,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Verifikasi Email Baru',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: widget.primaryText,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      otpReady
                          ? 'Masukkan kode OTP 6 digit yang telah dikirim ke email baru Anda.'
                          : 'Kirim kode OTP 6 digit ke email baru sebelum perubahan disimpan.',
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.4,
                        color: widget.secondaryText,
                      ),
                    ),
                    const SizedBox(height: 10),
                    ValueListenableBuilder<int>(
                      valueListenable: _cooldownSeconds,
                      builder: (_, cooldown, ____) {
                        return ValueListenableBuilder<bool>(
                          valueListenable: _isSendingOtp,
                          builder: (_, sendingOtp, _____) {
                            final disabled = sendingOtp || cooldown > 0;
                            final buttonText = sendingOtp
                                ? 'Mengirim OTP...'
                                : cooldown > 0
                                    ? 'Kirim Ulang (${cooldown}d)'
                                    : (otpReady
                                        ? 'Kirim Ulang Kode OTP'
                                        : 'Kirim Kode OTP');

                            return SizedBox(
                              width: double.infinity,
                              height: 40,
                              child: OutlinedButton.icon(
                                onPressed: disabled ? null : _sendEmailChangeOtp,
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
                                    : const Icon(
                                        Icons.send_rounded,
                                        size: 15,
                                      ),
                                label: Text(
                                  buttonText,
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
                    ),
                    if (otpReady) ...[
                      const SizedBox(height: 12),
                      Text(
                        'Kode OTP (6 Digit)',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: widget.primaryText,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _otpController,
                        keyboardType: TextInputType.number,
                        textInputAction: TextInputAction.done,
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
                        decoration: InputDecoration(
                          counterText: '',
                          hintText: 'Masukkan 6 digit OTP',
                          hintStyle: TextStyle(
                            color: widget.secondaryText.withOpacity(0.65),
                            fontSize: 13,
                            letterSpacing: 0,
                            fontWeight: FontWeight.w500,
                          ),
                          filled: true,
                          fillColor: widget.isDarkMode
                              ? AppColors.surfaceDark
                              : Colors.white,
                          prefixIcon: Icon(
                            Icons.pin_outlined,
                            size: 19,
                            color: widget.secondaryText,
                          ),
                          prefixIconConstraints:
                              const BoxConstraints(minWidth: 42),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: borderCol),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: borderCol),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                              color: Color(0xFF4F46E5),
                              width: 1.5,
                            ),
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                        ),
                      ),
                    ],
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }

  Widget _buildInlineNotice() {
    return ValueListenableBuilder<_InlineNotice?>(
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
        child: Column(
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
                    Icons.person_outline_rounded,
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
                        'Edit Profil',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: widget.primaryText,
                        ),
                      ),
                      Text(
                        'Perbarui foto, nama, dan email akun Anda',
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
            _buildPhotoSection(context),
            const SizedBox(height: 18),
            Text(
              'Nama Lengkap',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: widget.primaryText,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _nameController,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: widget.primaryText,
              ),
              decoration: _fieldDecoration(
                hint: 'Masukkan nama lengkap',
                prefixIcon: Icons.badge_outlined,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Alamat Email',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: widget.primaryText,
                    ),
                  ),
                ),
                _buildVerificationBadge(),
              ],
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.done,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: widget.primaryText,
              ),
              decoration: _fieldDecoration(
                hint: 'nama@email.com',
                prefixIcon: Icons.mail_outline_rounded,
              ),
            ),
            _buildEmailChangeOtpSection(),
            _buildInlineNotice(),
            const SizedBox(height: 20),
            ValueListenableBuilder<bool>(
              valueListenable: _isSaving,
              builder: (_, saving, __) {
                return ValueListenableBuilder<bool>(
                  valueListenable: _isSendingOtp,
                  builder: (_, sendingOtp, ___) {
                    return ValueListenableBuilder<bool>(
                      valueListenable: _isEmailChanged,
                      builder: (_, emailChanged, ____) {
                        return ValueListenableBuilder<String?>(
                          valueListenable: _otpSentForEmail,
                          builder: (_, sentEmail, _____) {
                            final currentNorm =
                                _emailController.text.trim().toLowerCase();
                            final otpReady = sentEmail == currentNorm;
                            final busy = saving || sendingOtp;

                            final String buttonLabel;
                            if (!emailChanged) {
                              buttonLabel = 'Simpan Perubahan';
                            } else if (otpReady) {
                              buttonLabel = 'Verifikasi & Simpan';
                            } else {
                              buttonLabel = 'Kirim OTP ke Email Baru';
                            }

                            return SizedBox(
                              width: double.infinity,
                              height: 48,
                              child: ElevatedButton(
                                onPressed: busy ? null : _submit,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF4F46E5),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  elevation: 0,
                                ),
                                child: busy
                                    ? const SizedBox(
                                        width: 22,
                                        height: 22,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : Text(
                                        buttonLabel,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 14,
                                          color: Colors.white,
                                        ),
                                      ),
                              ),
                            );
                          },
                        );
                      },
                    );
                  },
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
