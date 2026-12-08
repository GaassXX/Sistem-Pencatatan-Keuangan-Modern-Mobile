import 'package:flutter/material.dart';

import '../../constants/app_colors.dart';
import '../../models/wallet.dart';
import '../../services/api_service.dart';
import '../../utils/format_helper.dart';
import '../../utils/input_formatters.dart';

class WalletTransferResult {
  final String message;
  final Color color;

  const WalletTransferResult({
    required this.message,
    required this.color,
  });
}

class WalletTransferSheet extends StatefulWidget {
  final List<Wallet> activeWallets;

  const WalletTransferSheet({
    super.key,
    required this.activeWallets,
  });

  @override
  State<WalletTransferSheet> createState() => _WalletTransferSheetState();
}

class _WalletTransferSheetState extends State<WalletTransferSheet> {
  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _adminFeeController =
      TextEditingController(text: '0');
  final TextEditingController _notesController = TextEditingController();

  late final ValueNotifier<int> _fromId;
  late final ValueNotifier<int> _toId;
  final ValueNotifier<bool> _isSubmitting = ValueNotifier<bool>(false);

  @override
  void initState() {
    super.initState();
    _fromId = ValueNotifier<int>(widget.activeWallets.first.id);
    _toId = ValueNotifier<int>(widget.activeWallets[1].id);
  }

  @override
  void dispose() {
    _amountController.dispose();
    _adminFeeController.dispose();
    _notesController.dispose();
    _fromId.dispose();
    _toId.dispose();
    _isSubmitting.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final cleanAmt = _amountController.text.replaceAll('.', '').trim();
    final amt = double.tryParse(cleanAmt) ?? 0.0;
    if (amt <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nominal transfer harus lebih dari 0')),
      );
      return;
    }

    final cleanFee = _adminFeeController.text.replaceAll('.', '').trim();
    final fee = double.tryParse(cleanFee) ?? 0.0;
    final notes = _notesController.text.trim().isEmpty
        ? null
        : _notesController.text.trim();

    _isSubmitting.value = true;
    try {
      await ApiService.transferWallet(
        fromWalletId: _fromId.value,
        toWalletId: _toId.value,
        amount: amt,
        adminFee: fee,
        notes: notes,
      );
      if (!mounted) return;
      Navigator.pop(
        context,
        WalletTransferResult(
          message: 'Transfer ${formatRupiah(amt)} berhasil diproses!',
          color: const Color(0xFF10B981),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      _isSubmitting.value = false;
      final errStr = e.toString().replaceFirst('Exception: ', '');

      if (errStr.contains('Saldo tidak cukup')) {
        final confirm = await showDialog<bool>(
          context: context,
          builder: (dCtx) => AlertDialog(
            title: const Text('Saldo Tidak Cukup'),
            content: Text(
              '$errStr\n\nApakah Anda ingin tetap melanjutkan transfer dan membiarkan saldo dompet menjadi negatif (minus)?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dCtx, false),
                child: const Text('Batal'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFF59E0B),
                ),
                onPressed: () => Navigator.pop(dCtx, true),
                child: const Text(
                  'Ya, Izinkan Minus',
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
        );

        if (confirm == true && mounted) {
          _isSubmitting.value = true;
          try {
            final res = await ApiService.transferWallet(
              fromWalletId: _fromId.value,
              toWalletId: _toId.value,
              amount: amt,
              adminFee: fee,
              allowNegative: true,
              notes: notes,
            );
            if (!mounted) return;
            Navigator.pop(
              context,
              WalletTransferResult(
                message: res['message']?.toString() ??
                    'Transfer dengan saldo minus berhasil',
                color: const Color(0xFFF59E0B),
              ),
            );
            return;
          } catch (err2) {
            if (!mounted) return;
            _isSubmitting.value = false;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(err2.toString().replaceFirst('Exception: ', '')),
                backgroundColor: Colors.red,
              ),
            );
            return;
          }
        }
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(errStr), backgroundColor: Colors.red),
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

    InputDecoration fieldDecoration({
      String? hintText,
      String? prefixText,
    }) {
      return InputDecoration(
        prefixText: prefixText,
        prefixStyle: TextStyle(color: textColor, fontWeight: FontWeight.w600),
        hintText: hintText,
        hintStyle: TextStyle(color: subtextColor),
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
          borderSide: const BorderSide(color: Color(0xFF4F46E5), width: 1.5),
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      );
    }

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
              'Transfer Antar Dompet',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: textColor,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Pindahkan dana tanpa mengotori laporan pengeluaran & pemasukan',
              style: TextStyle(fontSize: 12, color: subtextColor),
            ),
            const SizedBox(height: 18),
            ListenableBuilder(
              listenable: Listenable.merge([_fromId, _toId]),
              builder: (_, __) {
                final fromId = _fromId.value;
                final toId = _toId.value;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Dari Sumber Dana (Asal)',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: textColor,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: inputBg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: borderColor),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<int>(
                          dropdownColor: cardBg,
                          isExpanded: true,
                          value: fromId,
                          items: widget.activeWallets.map((w) {
                            return DropdownMenuItem<int>(
                              value: w.id,
                              child: Row(
                                children: [
                                  Icon(
                                    w.iconData,
                                    size: 18,
                                    color: w.parsedColor,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      w.name,
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: textColor,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    formatRupiah(w.currentBalance),
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: subtextColor,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }).toList(),
                          onChanged: (newVal) {
                            if (newVal == null) return;
                            _fromId.value = newVal;
                            if (_toId.value == newVal) {
                              _toId.value = widget.activeWallets
                                  .firstWhere((w) => w.id != newVal)
                                  .id;
                            }
                          },
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Ke Sumber Dana (Tujuan)',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: textColor,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: inputBg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: borderColor),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<int>(
                          dropdownColor: cardBg,
                          isExpanded: true,
                          value: toId,
                          items: widget.activeWallets
                              .where((w) => w.id != fromId)
                              .map((w) {
                            return DropdownMenuItem<int>(
                              value: w.id,
                              child: Row(
                                children: [
                                  Icon(
                                    w.iconData,
                                    size: 18,
                                    color: w.parsedColor,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      w.name,
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: textColor,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    formatRupiah(w.currentBalance),
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: subtextColor,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }).toList(),
                          onChanged: (newVal) {
                            if (newVal != null) _toId.value = newVal;
                          },
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 14),
            Text(
              'Nominal Transfer',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: textColor,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _amountController,
              keyboardType: TextInputType.number,
              inputFormatters: [RupiahInputFormatter()],
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: textColor,
              ),
              decoration: fieldDecoration(prefixText: 'Rp ', hintText: '0'),
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Biaya Admin (Opsional)',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: textColor,
                  ),
                ),
                Text(
                  'Dicatat sbg Pengeluaran',
                  style: TextStyle(fontSize: 11, color: subtextColor),
                ),
              ],
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _adminFeeController,
              keyboardType: TextInputType.number,
              inputFormatters: [RupiahInputFormatter()],
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: textColor,
              ),
              decoration: fieldDecoration(prefixText: 'Rp ', hintText: '0'),
            ),
            const SizedBox(height: 14),
            Text(
              'Catatan (Opsional)',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: textColor,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _notesController,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: textColor,
              ),
              decoration: fieldDecoration(
                hintText: 'Misal: Top up GoPay dari BCA',
              ),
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
                            'Konfirmasi Transfer',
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
