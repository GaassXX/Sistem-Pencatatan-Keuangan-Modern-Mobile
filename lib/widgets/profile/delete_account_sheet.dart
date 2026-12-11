import 'package:flutter/material.dart';

import '../../constants/app_colors.dart';
import '../../models/user.dart';
import '../../services/api_service.dart';

class DeleteAccountSheet extends StatefulWidget {
  final User user;
  final bool isDarkMode;
  final Color primaryText;
  final Color secondaryText;

  const DeleteAccountSheet({
    super.key,
    required this.user,
    required this.isDarkMode,
    required this.primaryText,
    required this.secondaryText,
  });

  @override
  State<DeleteAccountSheet> createState() => _DeleteAccountSheetState();
}

class _DeleteAccountSheetState extends State<DeleteAccountSheet> {
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmController = TextEditingController();

  bool _obscurePassword = true;
  bool _isSubmitting = false;
  String? _errorMessage;

  bool get _needsPassword => !widget.user.hasGoogle;

  bool get _canSubmit {
    if (_isSubmitting) return false;
    final confirmOk = _confirmController.text.trim().toUpperCase() == 'HAPUS';
    if (!confirmOk) return false;
    if (_needsPassword && _passwordController.text.isEmpty) return false;
    return true;
  }

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _submitDelete() async {
    final confirmText = _confirmController.text.trim().toUpperCase();
    final password = _passwordController.text;

    if (confirmText != 'HAPUS') {
      setState(() {
        _errorMessage = 'Ketik HAPUS dengan benar untuk melanjutkan.';
      });
      return;
    }

    if (_needsPassword && password.isEmpty) {
      setState(() {
        _errorMessage = 'Masukkan kata sandi akun Anda untuk konfirmasi.';
      });
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      await ApiService.deleteAccount(
        password: _needsPassword ? password : null,
        confirmText: confirmText,
      );
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final borderColor =
        widget.isDarkMode ? AppColors.borderDark : AppColors.borderLight;
    final inputFill = widget.isDarkMode
        ? AppColors.bgDark
        : const Color(0xFFF8FAFC);
    final dangerBg = widget.isDarkMode
        ? AppColors.expense.withOpacity(0.14)
        : AppColors.expenseLight.withOpacity(0.65);
    final dangerBorder = widget.isDarkMode
        ? AppColors.expense.withOpacity(0.35)
        : AppColors.expense.withOpacity(0.30);

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 12, 20, bottomInset + 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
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
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: dangerBg,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.delete_forever_rounded,
                    color: AppColors.expense,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Hapus Akun Permanen',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: widget.primaryText,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        widget.user.email.isNotEmpty
                            ? widget.user.email
                            : 'Tindakan ini tidak dapat dibatalkan',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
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
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: dangerBg,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: dangerBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(
                        Icons.warning_amber_rounded,
                        color: AppColors.expense,
                        size: 18,
                      ),
                      SizedBox(width: 6),
                      Text(
                        'Perhatian Sebelum Menghapus',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: AppColors.expense,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _WarningBullet(
                    text:
                        'Akun dan email terdaftar Anda akan dicabut sepenuhnya dari sistem FinChat.',
                    textColor: widget.primaryText,
                  ),
                  const SizedBox(height: 5),
                  _WarningBullet(
                    text:
                        'Semua transaksi, dompet, anggaran, target tabungan, utang-piutang, kategori pribadi, dan foto profil akan dihapus permanen.',
                    textColor: widget.primaryText,
                  ),
                  const SizedBox(height: 5),
                  _WarningBullet(
                    text:
                        'Data yang sudah dihapus tidak dapat dipulihkan, namun email Anda bisa dipakai mendaftar ulang kapan saja.',
                    textColor: widget.primaryText,
                  ),
                ],
              ),
            ),
            if (_errorMessage != null) ...[
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.expense.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppColors.expense.withOpacity(0.4),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.error_outline_rounded,
                      color: AppColors.expense,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _errorMessage!,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.expense,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (_needsPassword) ...[
              const SizedBox(height: 16),
              Text(
                'Kata Sandi Akun',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: widget.secondaryText,
                ),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _passwordController,
                obscureText: _obscurePassword,
                enabled: !_isSubmitting,
                onChanged: (_) => setState(() {}),
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: widget.primaryText,
                ),
                decoration: InputDecoration(
                  hintText: 'Masukkan kata sandi Anda',
                  hintStyle: TextStyle(
                    color: widget.secondaryText.withOpacity(0.6),
                    fontSize: 13,
                  ),
                  filled: true,
                  fillColor: inputFill,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 14,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: borderColor),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: borderColor),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(
                      color: AppColors.expense,
                      width: 1.5,
                    ),
                  ),
                  suffixIcon: IconButton(
                    onPressed: () {
                      setState(() {
                        _obscurePassword = !_obscurePassword;
                      });
                    },
                    icon: Icon(
                      _obscurePassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      color: widget.secondaryText,
                      size: 20,
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 14),
            Text(
              'Ketik HAPUS untuk mengonfirmasi',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: widget.secondaryText,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _confirmController,
              enabled: !_isSubmitting,
              textCapitalization: TextCapitalization.characters,
              onChanged: (_) => setState(() {}),
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.2,
                color: widget.primaryText,
              ),
              decoration: InputDecoration(
                hintText: 'HAPUS',
                hintStyle: TextStyle(
                  color: widget.secondaryText.withOpacity(0.5),
                  fontSize: 13,
                  letterSpacing: 1.2,
                ),
                filled: true,
                fillColor: inputFill,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 14,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: borderColor),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: borderColor),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(
                    color: AppColors.expense,
                    width: 1.5,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed:
                        _isSubmitting ? null : () => Navigator.pop(context),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: borderColor),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Text(
                      'Batal',
                      style: TextStyle(
                        color: widget.primaryText,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: ElevatedButton.icon(
                    onPressed: _canSubmit ? _submitDelete : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.expense,
                      disabledBackgroundColor:
                          AppColors.expense.withOpacity(0.35),
                      foregroundColor: Colors.white,
                      disabledForegroundColor: Colors.white70,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: _isSubmitting
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.delete_forever_rounded, size: 18),
                    label: Text(
                      _isSubmitting ? 'Menghapus...' : 'Hapus Permanen',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
                      ),
                    ),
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

class _WarningBullet extends StatelessWidget {
  final String text;
  final Color textColor;

  const _WarningBullet({
    required this.text,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 5),
          child: Icon(
            Icons.circle,
            size: 5,
            color: AppColors.expense,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 12,
              height: 1.4,
              color: textColor.withOpacity(0.85),
            ),
          ),
        ),
      ],
    );
  }
}
