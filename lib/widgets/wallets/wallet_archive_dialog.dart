import 'package:flutter/material.dart';

import '../../constants/app_colors.dart';
import '../../models/wallet.dart';
import '../../services/api_service.dart';
import '../../utils/format_helper.dart';

class WalletArchiveDialog extends StatefulWidget {
  final Wallet wallet;
  final List<Wallet> otherActiveWallets;

  const WalletArchiveDialog({
    super.key,
    required this.wallet,
    required this.otherActiveWallets,
  });

  @override
  State<WalletArchiveDialog> createState() => _WalletArchiveDialogState();
}

class _WalletArchiveDialogState extends State<WalletArchiveDialog> {
  final ValueNotifier<int?> _transferToId = ValueNotifier<int?>(null);
  final ValueNotifier<bool> _isSubmitting = ValueNotifier<bool>(false);

  @override
  void dispose() {
    _transferToId.dispose();
    _isSubmitting.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    _isSubmitting.value = true;
    try {
      await ApiService.archiveWallet(
        widget.wallet.id,
        transferToWalletId: _transferToId.value,
      );
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      _isSubmitting.value = false;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDarkMode ? AppColors.surfaceDark : Colors.white;
    final textColor =
        isDarkMode ? AppColors.textDarkPrimary : const Color(0xFF1E293B);
    final subtextColor =
        isDarkMode ? AppColors.textDarkSecondary : const Color(0xFF64748B);
    final wallet = widget.wallet;

    return AlertDialog(
      backgroundColor: cardBg,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Text(
        wallet.isArchived ? 'Pulihkan Dompet?' : 'Arsipkan Dompet?',
        style: TextStyle(color: textColor, fontWeight: FontWeight.w700),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            wallet.isArchived
                ? 'Dompet "${wallet.name}" akan kembali aktif dan dapat dipilih untuk transaksi.'
                : 'Dompet "${wallet.name}" tidak akan muncul pada pilihan transaksi baru. Riwayat transaksi masa lalu tetap tersimpan.',
            style: TextStyle(fontSize: 13, color: textColor),
          ),
          if (!wallet.isArchived &&
              wallet.currentBalance > 0 &&
              widget.otherActiveWallets.isNotEmpty) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: isDarkMode
                    ? AppColors.surfaceDarkHigh
                    : const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Pindahkan sisa saldo ${formatRupiah(wallet.currentBalance)} ke:',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: isDarkMode
                          ? AppColors.textDarkPrimary
                          : const Color(0xFF92400E),
                    ),
                  ),
                  const SizedBox(height: 6),
                  ValueListenableBuilder<int?>(
                    valueListenable: _transferToId,
                    builder: (_, transferToId, __) {
                      return DropdownButton<int?>(
                        dropdownColor: cardBg,
                        isExpanded: true,
                        value: transferToId,
                        hint: Text(
                          'Pilih dompet tujuan (opsional)',
                          style: TextStyle(fontSize: 12, color: subtextColor),
                        ),
                        items: [
                          DropdownMenuItem<int?>(
                            value: null,
                            child: Text(
                              'Biarkan di dompet ini (tidak ditransfer)',
                              style: TextStyle(fontSize: 12, color: textColor),
                            ),
                          ),
                          ...widget.otherActiveWallets.map(
                            (w) => DropdownMenuItem<int?>(
                              value: w.id,
                              child: Text(
                                '${w.name} (${formatRupiah(w.currentBalance)})',
                                style:
                                    TextStyle(fontSize: 12, color: textColor),
                              ),
                            ),
                          ),
                        ],
                        onChanged: (val) => _transferToId.value = val,
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Batal'),
        ),
        ValueListenableBuilder<bool>(
          valueListenable: _isSubmitting,
          builder: (_, submitting, __) {
            return ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: wallet.isArchived
                    ? const Color(0xFF10B981)
                    : const Color(0xFFEF4444),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              onPressed: submitting ? null : _submit,
              child: submitting
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                  : Text(
                      wallet.isArchived ? 'Pulihkan' : 'Arsipkan',
                      style: const TextStyle(color: Colors.white),
                    ),
            );
          },
        ),
      ],
    );
  }
}
