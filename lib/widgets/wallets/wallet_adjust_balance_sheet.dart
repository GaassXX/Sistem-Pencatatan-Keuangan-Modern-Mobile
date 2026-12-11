import 'package:flutter/material.dart';

import '../../constants/app_colors.dart';
import '../../models/wallet.dart';
import '../../services/api_service.dart';
import '../../utils/format_helper.dart';
import '../../utils/input_formatters.dart';

class WalletAdjustBalanceSheet extends StatefulWidget {
  final Wallet wallet;

  const WalletAdjustBalanceSheet({
    super.key,
    required this.wallet,
  });

  @override
  State<WalletAdjustBalanceSheet> createState() =>
      _WalletAdjustBalanceSheetState();
}

class _WalletAdjustBalanceSheetState extends State<WalletAdjustBalanceSheet> {
  late final TextEditingController _realBalanceController;
  late final ValueNotifier<double> _realValue;
  final ValueNotifier<bool> _isSubmitting = ValueNotifier<bool>(false);

  @override
  void initState() {
    super.initState();
    final initial = widget.wallet.currentBalance;
    _realBalanceController = TextEditingController(
      text: initial
          .round()
          .toString()
          .replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.'),
    );
    _realValue = ValueNotifier<double>(initial);
  }

  @override
  void dispose() {
    _realBalanceController.dispose();
    _realValue.dispose();
    _isSubmitting.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final clean = _realBalanceController.text.replaceAll('.', '').trim();
    final targetBalance = double.tryParse(clean) ?? _realValue.value;
    _realValue.value = targetBalance;

    _isSubmitting.value = true;
    try {
      await ApiService.adjustWalletBalance(widget.wallet.id, targetBalance);
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      _isSubmitting.value = false;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDarkMode ? AppColors.surfaceDark : Colors.white;
    final inputBg = isDarkMode ? AppColors.bgDark : const Color(0xFFF8FAFC);
    final borderColor =
        isDarkMode ? AppColors.borderDark : const Color(0xFFE2E8F0);
    final textColor =
        isDarkMode ? AppColors.textDarkPrimary : const Color(0xFF1E293B);
    final subtextColor =
        isDarkMode ? AppColors.textDarkSecondary : const Color(0xFF64748B);

    return Container(
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.fromLTRB(
        24,
        20,
        24,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color:
                      isDarkMode ? AppColors.borderDark : Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Sesuaikan Saldo (${widget.wallet.name})',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: textColor,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Masukkan saldo riil yang ada di rekening / tangan Anda saat ini',
              style: TextStyle(fontSize: 12, color: subtextColor),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDarkMode
                    ? AppColors.surfaceDarkHigh
                    : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Saldo di Aplikasi:',
                    style: TextStyle(fontSize: 12, color: subtextColor),
                  ),
                  Text(
                    formatRupiah(widget.wallet.currentBalance),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: textColor,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Saldo Riil Sebenarnya',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: textColor,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _realBalanceController,
              keyboardType: TextInputType.number,
              inputFormatters: [RupiahInputFormatter()],
              onChanged: (val) {
                final clean = val.replaceAll('.', '').trim();
                _realValue.value = double.tryParse(clean) ?? 0.0;
              },
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: textColor,
              ),
              decoration: InputDecoration(
                prefixText: 'Rp ',
                prefixStyle:
                    TextStyle(color: textColor, fontWeight: FontWeight.w600),
                filled: true,
                fillColor: inputBg,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: borderColor),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: borderColor),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide:
                      const BorderSide(color: Color(0xFF4F46E5), width: 1.5),
                ),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              ),
            ),
            const SizedBox(height: 12),
            ValueListenableBuilder<double>(
              valueListenable: _realValue,
              builder: (_, realVal, __) {
                final diff = realVal - widget.wallet.currentBalance;
                if (diff.abs() <= 0.01) return const SizedBox.shrink();
                return Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: diff > 0
                        ? const Color(0xFFD1FAE5)
                        : const Color(0xFFFEE2E2),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        diff > 0
                            ? Icons.arrow_upward_rounded
                            : Icons.arrow_downward_rounded,
                        size: 16,
                        color: diff > 0
                            ? const Color(0xFF059669)
                            : const Color(0xFFDC2626),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          diff > 0
                              ? 'Selisih +${formatRupiah(diff)} akan dicatat sebagai Penyesuaian Saldo (Pemasukan)'
                              : 'Selisih -${formatRupiah(diff.abs())} akan dicatat sebagai Penyesuaian Saldo (Pengeluaran)',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: diff > 0
                                ? const Color(0xFF065F46)
                                : const Color(0xFF991B1B),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 24),
            ValueListenableBuilder<bool>(
              valueListenable: _isSubmitting,
              builder: (_, submitting, __) {
                return SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF4F46E5),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 0,
                    ),
                    onPressed: submitting ? null : _submit,
                    child: submitting
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          )
                        : const Text(
                            'Simpan Penyesuaian',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
