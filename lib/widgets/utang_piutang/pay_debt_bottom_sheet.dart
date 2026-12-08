import 'package:flutter/material.dart';

import '../../constants/app_colors.dart';
import '../../models/debt_item.dart';
import '../../models/wallet.dart';
import '../../services/api_service.dart';
import '../../utils/category_helper.dart';
import '../../utils/input_formatters.dart';

class PayDebtBottomSheet extends StatefulWidget {
  final DebtItem item;
  final Future<void> Function({
    required double amount,
    int? walletId,
    required String source,
    String? date,
    String? description,
  }) onConfirm;

  const PayDebtBottomSheet({
    super.key,
    required this.item,
    required this.onConfirm,
  });

  @override
  State<PayDebtBottomSheet> createState() => _PayDebtBottomSheetState();
}

class _PayDebtBottomSheetState extends State<PayDebtBottomSheet> {
  final _amountController = TextEditingController();
  final _descController = TextEditingController();

  late final ValueNotifier<bool> _isFullPaymentNotifier;
  late final ValueNotifier<double> _enteredAmountNotifier;

  List<Wallet> _wallets = [];
  bool _isLoadingWallets = true;
  int? _selectedWalletId;
  String _selectedSource = 'cash'; // 'cash', 'emoney', 'bank'

  final DateTime _paymentDate = DateTime.now();
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    final initialAmount = widget.item.remainingAmount;
    _isFullPaymentNotifier = ValueNotifier<bool>(true);
    _enteredAmountNotifier = ValueNotifier<double>(initialAmount);

    _amountController.text = _formatNominal(initialAmount);
    _descController.text = widget.item.installmentsCount > 0
        ? 'Angsuran ke-${widget.item.installmentsCount + 1}'
        : (widget.item.isDebt ? 'Pembayaran pertama' : 'Penerimaan pertama');
    _loadWallets();
  }

  String _formatNominal(double value) {
    return value
        .round()
        .toString()
        .replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.');
  }

  Future<void> _loadWallets() async {
    setState(() => _isLoadingWallets = true);
    try {
      final res = await ApiService.getWallets();
      final raw = res['wallets'] as List? ?? [];
      final List<Wallet> list = [];
      for (final item in raw) {
        if (item is Map<String, dynamic>) {
          final w = Wallet.fromJson(item);
          if (!w.isArchived) list.add(w);
        }
      }
      if (!mounted) return;
      setState(() {
        _wallets = list;
        _isLoadingWallets = false;
        if (_wallets.isNotEmpty) {
          _selectedWalletId = _wallets.first.id;
          _selectedSource = _wallets.first.type;
        }
      });
    } catch (_) {
      if (mounted) {
        setState(() => _isLoadingWallets = false);
      }
    }
  }

  Wallet? get _selectedWallet {
    if (_selectedWalletId == null || _wallets.isEmpty) return null;
    for (final w in _wallets) {
      if (w.id == _selectedWalletId) return w;
    }
    return null;
  }

  @override
  void dispose() {
    _amountController.dispose();
    _descController.dispose();
    _isFullPaymentNotifier.dispose();
    _enteredAmountNotifier.dispose();
    super.dispose();
  }

  Future<void> _handlePay() async {
    final amountText =
        _amountController.text.replaceAll('.', '').replaceAll(',', '').trim();
    final amount = double.tryParse(amountText) ?? 0.0;

    if (amount <= 0) {
      setState(() => _errorMessage = 'Nominal pembayaran harus lebih dari 0');
      return;
    }

    if (amount > widget.item.remainingAmount) {
      setState(
        () => _errorMessage =
            'Nominal melebihi sisa tagihan (${formatRupiahTx(widget.item.remainingAmount)})',
      );
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final dateStr =
          '${_paymentDate.year.toString().padLeft(4, '0')}-${_paymentDate.month.toString().padLeft(2, '0')}-${_paymentDate.day.toString().padLeft(2, '0')}';
      await widget.onConfirm(
        amount: amount,
        walletId: _selectedWalletId,
        source: _selectedSource,
        date: dateStr,
        description: _descController.text.trim().isEmpty
            ? null
            : _descController.text.trim(),
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = e.toString().replaceAll('Exception:', '').trim();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final textColor =
        isDark ? AppColors.textDarkPrimary : AppColors.textPrimary;
    final secondaryText =
        isDark ? AppColors.textDarkSecondary : AppColors.textSecondary;

    final actionTitle = widget.item.isDebt ? 'Bayar Utang' : 'Terima Piutang';
    final selectedWallet = _selectedWallet;

    return Container(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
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
                  color: Colors.grey.withOpacity(0.3),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  actionTitle,
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w700,
                    color: textColor,
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close, size: 20),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF0F172A)
                    : const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isDark
                      ? const Color(0xFF334155)
                      : const Color(0xFFE2E8F0),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.item.isDebt ? 'Pemberi Pinjaman' : 'Peminjam',
                        style: TextStyle(fontSize: 11, color: secondaryText),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        widget.item.personName,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: textColor,
                        ),
                      ),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        'Sisa yang Harus Dibayar',
                        style: TextStyle(fontSize: 11, color: secondaryText),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        formatRupiahTx(widget.item.remainingAmount),
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF059669),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (_errorMessage != null)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.red.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline, color: Colors.red, size: 16),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _errorMessage!,
                        style: const TextStyle(color: Colors.red, fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
            ValueListenableBuilder<bool>(
              valueListenable: _isFullPaymentNotifier,
              builder: (context, isFullPayment, _) {
                return Row(
                  children: [
                    Expanded(
                      child: ChoiceChip(
                        label: const Center(child: Text('Lunasi Seluruh Sisa')),
                        selected: isFullPayment,
                        selectedColor: const Color(0xFF059669),
                        labelStyle: TextStyle(
                          color: isFullPayment ? Colors.white : textColor,
                          fontWeight: FontWeight.w600,
                          fontSize: 11.5,
                        ),
                        onSelected: (val) {
                          if (!val) return;
                          _isFullPaymentNotifier.value = true;
                          _enteredAmountNotifier.value =
                              widget.item.remainingAmount;
                          _amountController.text =
                              _formatNominal(widget.item.remainingAmount);
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ChoiceChip(
                        label: const Center(
                          child: Text('Bayar Sebagian / Cicil'),
                        ),
                        selected: !isFullPayment,
                        selectedColor: const Color(0xFF5B4DFF),
                        labelStyle: TextStyle(
                          color: !isFullPayment ? Colors.white : textColor,
                          fontWeight: FontWeight.w600,
                          fontSize: 11.5,
                        ),
                        onSelected: (val) {
                          if (val) _isFullPaymentNotifier.value = false;
                        },
                      ),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _amountController,
              keyboardType: TextInputType.number,
              inputFormatters: [RupiahInputFormatter()],
              decoration: InputDecoration(
                labelText: 'Nominal Bayar (Rp)',
                prefixText: 'Rp ',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onChanged: (val) {
                final amt = double.tryParse(val.replaceAll('.', '')) ?? 0.0;
                _enteredAmountNotifier.value = amt;
                if (amt < widget.item.remainingAmount &&
                    _isFullPaymentNotifier.value) {
                  _isFullPaymentNotifier.value = false;
                } else if (amt == widget.item.remainingAmount &&
                    !_isFullPaymentNotifier.value) {
                  _isFullPaymentNotifier.value = true;
                }
              },
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  widget.item.isDebt
                      ? 'Sumber Dana (Bayar dari)'
                      : 'Rekening / Dompet Tujuan',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: textColor,
                  ),
                ),
                if (selectedWallet != null)
                  Text(
                    'Saldo: ${formatRupiahTx(selectedWallet.currentBalance)}',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: selectedWallet.currentBalance < 0
                          ? Colors.red
                          : const Color(0xFF059669),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            _buildWalletSelector(isDark, textColor, secondaryText),
            if (widget.item.isDebt && selectedWallet != null)
              ValueListenableBuilder<double>(
                valueListenable: _enteredAmountNotifier,
                builder: (context, enteredAmount, _) {
                  if (enteredAmount <= selectedWallet.currentBalance) {
                    return const SizedBox.shrink();
                  }
                  return Container(
                    margin: const EdgeInsets.only(top: 8),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                    decoration: BoxDecoration(
                      color: Colors.amber.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: Colors.amber.shade700.withOpacity(0.3),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.warning_amber_rounded,
                          size: 16,
                          color: Colors.amber.shade800,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Saldo ${selectedWallet.name} kurang dari nominal bayar. Saldo akan minus jika dilanjutkan.',
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.amber.shade900,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            const SizedBox(height: 14),
            TextField(
              controller: _descController,
              decoration: InputDecoration(
                labelText: 'Catatan Pembayaran (Opsional)',
                hintText: 'Contoh: Angsuran ke-1, Cicilan bulan Okt',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton.icon(
                onPressed: _isLoading ? null : _handlePay,
                icon: const Icon(Icons.check_circle_outline, size: 18),
                label: _isLoading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : ValueListenableBuilder<bool>(
                        valueListenable: _isFullPaymentNotifier,
                        builder: (_, isFullPayment, __) => Text(
                          isFullPayment ? 'Lunasi Sekarang' : 'Catat Angsuran',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF059669),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWalletSelector(
    bool isDark,
    Color textColor,
    Color secondaryText,
  ) {
    if (_isLoadingWallets) {
      return Container(
        height: 52,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Color(0xFF059669),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              'Memuat dompet & rekening...',
              style: TextStyle(fontSize: 11.5, color: secondaryText),
            ),
          ],
        ),
      );
    }

    if (_wallets.isEmpty) {
      return Row(
        children: [
          _buildSourceOption('cash', 'Tunai', Icons.payments_outlined, isDark),
          const SizedBox(width: 8),
          _buildSourceOption(
            'emoney',
            'E-Money',
            Icons.account_balance_wallet_outlined,
            isDark,
          ),
          const SizedBox(width: 8),
          _buildSourceOption(
            'bank',
            'Transfer Bank',
            Icons.account_balance_outlined,
            isDark,
          ),
        ],
      );
    }

    return SizedBox(
      height: 64,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _wallets.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (ctx, index) {
          final w = _wallets[index];
          final isSelected = _selectedWalletId == w.id;
          final isMinus = w.currentBalance < 0;

          return GestureDetector(
            onTap: () {
              setState(() {
                _selectedWalletId = w.id;
                _selectedSource = w.type;
              });
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: isSelected
                    ? const Color(0xFF059669).withOpacity(isDark ? 0.25 : 0.12)
                    : (isDark
                        ? const Color(0xFF0F172A)
                        : const Color(0xFFF8FAFC)),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isSelected
                      ? const Color(0xFF059669)
                      : (isDark
                          ? const Color(0xFF334155)
                          : const Color(0xFFE2E8F0)),
                  width: isSelected ? 1.5 : 1,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: w.parsedColor.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(w.iconData, size: 18, color: w.parsedColor),
                  ),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        w.name,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight:
                              isSelected ? FontWeight.w700 : FontWeight.w600,
                          color: isSelected
                              ? const Color(0xFF059669)
                              : textColor,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        formatRupiahTx(w.currentBalance),
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: isMinus
                              ? Colors.red
                              : (isSelected
                                  ? const Color(0xFF059669)
                                  : secondaryText),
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
  }

  Widget _buildSourceOption(
    String code,
    String label,
    IconData icon,
    bool isDark,
  ) {
    final isSelected = _selectedSource == code;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _selectedSource = code),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: isSelected
                ? const Color(0xFF059669).withOpacity(isDark ? 0.25 : 0.12)
                : (isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC)),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isSelected
                  ? const Color(0xFF059669)
                  : (isDark
                      ? const Color(0xFF334155)
                      : const Color(0xFFE2E8F0)),
              width: isSelected ? 1.5 : 1,
            ),
          ),
          child: Column(
            children: [
              Icon(
                icon,
                size: 20,
                color: isSelected
                    ? const Color(0xFF059669)
                    : (isDark ? Colors.white60 : Colors.grey),
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: isSelected
                      ? const Color(0xFF059669)
                      : (isDark ? Colors.white70 : Colors.black87),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
