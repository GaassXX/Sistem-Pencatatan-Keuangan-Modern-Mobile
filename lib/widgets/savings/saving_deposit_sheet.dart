import 'package:flutter/material.dart';

import '../../constants/app_colors.dart';
import '../../models/wallet.dart';
import '../../services/api_service.dart';
import '../../utils/category_helper.dart';
import '../../utils/input_formatters.dart';
import '../../utils/saving_helper.dart';

class SavingDepositSheet extends StatefulWidget {
  final dynamic saving;
  final List<Wallet> wallets;

  const SavingDepositSheet({
    super.key,
    required this.saving,
    required this.wallets,
  });

  @override
  State<SavingDepositSheet> createState() => _SavingDepositSheetState();
}

class _SavingDepositSheetState extends State<SavingDepositSheet> {
  final TextEditingController _amtCtrl = TextEditingController();
  final TextEditingController _noteCtrl = TextEditingController();

  final ValueNotifier<double> _enteredAmount = ValueNotifier<double>(0);
  late final ValueNotifier<int?> _selectedWalletId;
  final ValueNotifier<bool> _isSaving = ValueNotifier<bool>(false);

  @override
  void initState() {
    super.initState();
    _selectedWalletId = ValueNotifier<int?>(
      widget.wallets.isNotEmpty ? widget.wallets.first.id : null,
    );
  }

  @override
  void dispose() {
    _amtCtrl.dispose();
    _noteCtrl.dispose();
    _enteredAmount.dispose();
    _selectedWalletId.dispose();
    _isSaving.dispose();
    super.dispose();
  }

  void _applyQuickAmount(double amt) {
    final formatter = RupiahInputFormatter();
    final newVal = formatter.formatEditUpdate(
      _amtCtrl.value,
      TextEditingValue(text: amt.toStringAsFixed(0)),
    );
    _amtCtrl.value = newVal;
    _enteredAmount.value = amt;
  }

  Future<bool> _confirmLowBalance(Wallet wallet, double depositAmt) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (dCtx) {
        final dark = Theme.of(dCtx).brightness == Brightness.dark;
        return AlertDialog(
          backgroundColor: dark ? AppColors.surfaceDark : Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.expense.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.warning_amber_rounded,
                  color: AppColors.expense,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Saldo Tidak Cukup',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: dark
                        ? AppColors.textDarkPrimary
                        : AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          content: Text(
            'Nominal setoran (${formatRupiahTx(depositAmt)}) melebihi '
            'saldo dompet "${wallet.name}" (${formatRupiahTx(wallet.currentBalance)}).\n\n'
            'Tetap lanjutkan setor tabungan?',
            style: TextStyle(
              fontSize: 13,
              height: 1.5,
              color: dark
                  ? AppColors.textDarkSecondary
                  : AppColors.textSecondary,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dCtx, false),
              child: Text(
                'Batal',
                style: TextStyle(
                  color: dark
                      ? AppColors.textDarkSecondary
                      : AppColors.textSecondary,
                ),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.expense,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: () => Navigator.pop(dCtx, true),
              child: const Text('Tetap Setor'),
            ),
          ],
        );
      },
    );
    return result == true;
  }

  Future<void> _showErrorDialog(String errMsg) async {
    await showDialog<void>(
      context: context,
      builder: (dCtx) {
        final dark = Theme.of(dCtx).brightness == Brightness.dark;
        return AlertDialog(
          backgroundColor: dark ? AppColors.surfaceDark : Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.expense.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.error_outline_rounded,
                  color: AppColors.expense,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Setor Gagal',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: dark
                        ? AppColors.textDarkPrimary
                        : AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          content: Text(
            errMsg,
            style: TextStyle(
              fontSize: 13,
              height: 1.5,
              color: dark
                  ? AppColors.textDarkSecondary
                  : AppColors.textSecondary,
            ),
          ),
          actions: [
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryBrand,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: () => Navigator.pop(dCtx),
              child: const Text('Mengerti'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _submit() async {
    final raw = _amtCtrl.text.replaceAll(RegExp(r'[^0-9]'), '');
    final depositAmt = double.tryParse(raw) ?? 0;
    if (depositAmt <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Masukkan jumlah setoran'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final walletId = _selectedWalletId.value;
    if (walletId != null && widget.wallets.isNotEmpty) {
      final matched = widget.wallets.where((w) => w.id == walletId);
      if (matched.isNotEmpty && depositAmt > matched.first.currentBalance) {
        final proceed = await _confirmLowBalance(matched.first, depositAmt);
        if (!proceed || !mounted) return;
      }
    }

    _isSaving.value = true;
    try {
      final now = DateTime.now();
      final rawId = widget.saving['id'];
      final int savingId =
          rawId is num ? rawId.toInt() : int.parse(rawId.toString());

      await ApiService.addSavingDeposit(
        savingId: savingId,
        amount: depositAmt,
        date:
            '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}',
        walletId: walletId,
        note: _noteCtrl.text.trim().isEmpty ? null : _noteCtrl.text.trim(),
      );
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      _isSaving.value = false;
      final errMsg = e.toString().replaceFirst('Exception: ', '').trim();
      await _showErrorDialog(errMsg);
    }
  }

  InputDecoration _inputDeco(String hint, bool isDark) {
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(
        color: isDark ? AppColors.textDarkSecondary : AppColors.textSecondary,
        fontSize: 14,
      ),
      filled: true,
      fillColor: isDark ? AppColors.bgDark : AppColors.bgLight,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(
          color: isDark ? AppColors.borderDark : AppColors.borderLight,
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.primaryBrand, width: 2),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    );
  }

  Widget _inputLabel(String text, bool isDark) {
    return Text(
      text,
      style: TextStyle(
        fontWeight: FontWeight.w700,
        fontSize: 13,
        color: isDark ? AppColors.textDarkSecondary : AppColors.textSecondary,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        isDark ? AppColors.textDarkPrimary : AppColors.textPrimary;
    final secondaryText =
        isDark ? AppColors.textDarkSecondary : AppColors.textSecondary;

    final currentAmount = amountValue(widget.saving['current_amount']);
    final targetAmount = amountValue(widget.saving['target_amount']);
    final remaining = amountValue(widget.saving['remaining_amount']);
    final currentProgress =
        (amountValue(widget.saving['progress']) / 100).clamp(0.0, 1.0);

    return AnimatedPadding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      duration: const Duration(milliseconds: 180),
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.85,
        ),
        decoration: BoxDecoration(
          color: isDark ? AppColors.surfaceDark : Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              margin: const EdgeInsets.only(top: 12, bottom: 4),
              width: 45,
              height: 5,
              decoration: BoxDecoration(
                color: isDark ? AppColors.borderDark : AppColors.borderLight,
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Row(
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.account_balance_wallet_rounded,
                            size: 20,
                            color: AppColors.income,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Setor Tabungan',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: textColor,
                            ),
                          ),
                        ],
                      ),
                      Text(
                        widget.saving['name']?.toString() ?? '',
                        style: TextStyle(fontSize: 13, color: secondaryText),
                      ),
                    ],
                  ),
                  const Spacer(),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: Icon(Icons.close_rounded, color: secondaryText),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Terkumpul: ${formatRupiahTx(currentAmount)}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.income,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        'Target: ${formatRupiahTx(targetAmount)}',
                        style: TextStyle(fontSize: 12, color: secondaryText),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: LinearProgressIndicator(
                      value: currentProgress,
                      backgroundColor:
                          isDark ? AppColors.borderDark : AppColors.borderLight,
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        AppColors.primaryBrand,
                      ),
                      minHeight: 8,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            const Divider(height: 16),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _inputLabel('Jumlah Cepat', isDark),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ...SavingHelper.quickDepositAmounts.map(
                          (amt) => GestureDetector(
                            onTap: () => _applyQuickAmount(amt),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? AppColors.bgDark
                                    : AppColors.bgLight,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: isDark
                                      ? AppColors.borderDark
                                      : AppColors.borderLight,
                                ),
                              ),
                              child: Text(
                                '+${formatRupiahTx(amt)}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.primaryBrand,
                                ),
                              ),
                            ),
                          ),
                        ),
                        if (remaining > 0)
                          GestureDetector(
                            onTap: () => _applyQuickAmount(remaining),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color:
                                    const Color(0xFF10B981).withOpacity(0.1),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: AppColors.income),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.flag_rounded,
                                    size: 14,
                                    color: AppColors.income,
                                  ),
                                  SizedBox(width: 4),
                                  Text(
                                    'Penuhi Target',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.income,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _inputLabel('Jumlah Setoran', isDark),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _amtCtrl,
                      keyboardType: TextInputType.number,
                      inputFormatters: [RupiahInputFormatter()],
                      onChanged: (val) {
                        _enteredAmount.value = double.tryParse(
                              val.replaceAll(RegExp(r'[^0-9]'), ''),
                            ) ??
                            0;
                      },
                      style: TextStyle(color: textColor),
                      decoration: _inputDeco('Rp 0', isDark),
                    ),
                    ValueListenableBuilder<double>(
                      valueListenable: _enteredAmount,
                      builder: (_, rawAmt, __) {
                        if (rawAmt <= 0) return const SizedBox.shrink();
                        final afterDeposit = currentAmount + rawAmt;
                        final previewPct = targetAmount > 0
                            ? (afterDeposit / targetAmount * 100)
                                .clamp(0.0, 100.0)
                            : 0.0;
                        return Container(
                          margin: const EdgeInsets.only(top: 10),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.primaryBrand.withOpacity(0.08),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.info_outline_rounded,
                                size: 16,
                                color: AppColors.primaryBrand,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Setelah setor: ${formatRupiahTx(afterDeposit)} / ${formatRupiahTx(targetAmount)} (${previewPct.toStringAsFixed(1)}%)',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.primaryBrand,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 16),
                    if (widget.wallets.isNotEmpty) ...[
                      _inputLabel('Sumber Dana', isDark),
                      const SizedBox(height: 8),
                      ValueListenableBuilder<int?>(
                        valueListenable: _selectedWalletId,
                        builder: (_, selectedWalletId, __) {
                          return SizedBox(
                            height: 62,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: widget.wallets.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(width: 8),
                              itemBuilder: (_, i) {
                                final w = widget.wallets[i];
                                final sel = selectedWalletId == w.id;
                                return GestureDetector(
                                  onTap: () => _selectedWalletId.value = w.id,
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 160),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: sel
                                          ? AppColors.primaryBrand.withOpacity(
                                              isDark ? 0.25 : 0.1,
                                            )
                                          : (isDark
                                              ? AppColors.bgDark
                                              : AppColors.bgLight),
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: sel
                                            ? AppColors.primaryBrand
                                            : (isDark
                                                ? AppColors.borderDark
                                                : AppColors.borderLight),
                                        width: sel ? 1.5 : 1,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.all(6),
                                          decoration: BoxDecoration(
                                            color:
                                                w.parsedColor.withOpacity(0.15),
                                            borderRadius:
                                                BorderRadius.circular(8),
                                          ),
                                          child: Icon(
                                            w.iconData,
                                            size: 16,
                                            color: w.parsedColor,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            Text(
                                              w.name,
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w700,
                                                color: sel
                                                    ? AppColors.primaryBrand
                                                    : textColor,
                                              ),
                                            ),
                                            Text(
                                              formatRupiahTx(w.currentBalance),
                                              style: TextStyle(
                                                fontSize: 10.5,
                                                color: secondaryText,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 16),
                    ],
                    _inputLabel('Catatan (opsional)', isDark),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _noteCtrl,
                      maxLines: 2,
                      style: TextStyle(color: textColor),
                      decoration: _inputDeco('tambah catatan...', isDark),
                    ),
                    const SizedBox(height: 28),
                    ValueListenableBuilder<bool>(
                      valueListenable: _isSaving,
                      builder: (_, saving, __) {
                        return SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: saving ? null : _submit,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.income,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                              elevation: 0,
                            ),
                            child: saving
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      color: Colors.white,
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Text(
                                    'Konfirmasi Setoran',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
