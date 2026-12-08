import 'package:flutter/material.dart';

import '../../constants/app_colors.dart';
import '../../models/wallet.dart';
import '../../services/api_service.dart';
import '../../utils/input_formatters.dart';

class WalletFormSheet extends StatefulWidget {
  final Wallet? walletToEdit;

  const WalletFormSheet({
    super.key,
    this.walletToEdit,
  });

  bool get isEdit => walletToEdit != null;

  @override
  State<WalletFormSheet> createState() => _WalletFormSheetState();
}

class _WalletFormSheetState extends State<WalletFormSheet> {
  static const List<String> _colors = [
    '#10B981', // Emerald
    '#3B82F6', // Blue
    '#6366F1', // Indigo
    '#8B5CF6', // Purple
    '#EC4899', // Pink
    '#F59E0B', // Amber
    '#EF4444', // Red
    '#6B7280', // Gray
  ];

  static const List<(String, String, IconData)> _types = [
    ('cash', 'Tunai', Icons.payments_rounded),
    ('bank', 'Bank / M-Banking', Icons.account_balance_rounded),
    ('emoney', 'E-Wallet / E-Money', Icons.account_balance_wallet_rounded),
    ('other', 'Lainnya', Icons.category_rounded),
  ];

  late final TextEditingController _nameController;
  late final TextEditingController _initialBalanceController;
  late final ValueNotifier<String> _selectedType;
  late final ValueNotifier<String> _selectedColor;
  final ValueNotifier<bool> _isSaving = ValueNotifier<bool>(false);

  @override
  void initState() {
    super.initState();
    final edit = widget.walletToEdit;
    _nameController = TextEditingController(text: edit?.name ?? '');
    _initialBalanceController =
        TextEditingController(text: widget.isEdit ? '' : '0');
    _selectedType = ValueNotifier<String>(edit?.type ?? 'cash');
    _selectedColor = ValueNotifier<String>(edit?.color ?? '#10B981');
  }

  @override
  void dispose() {
    _nameController.dispose();
    _initialBalanceController.dispose();
    _selectedType.dispose();
    _selectedColor.dispose();
    _isSaving.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nama dompet wajib diisi')),
      );
      return;
    }

    _isSaving.value = true;
    try {
      if (widget.isEdit) {
        await ApiService.updateWallet(
          widget.walletToEdit!.id,
          name: name,
          type: _selectedType.value,
          color: _selectedColor.value,
        );
      } else {
        final cleanStr =
            _initialBalanceController.text.replaceAll('.', '').trim();
        final initialAmt = double.tryParse(cleanStr) ?? 0.0;
        await ApiService.createWallet(
          name: name,
          type: _selectedType.value,
          initialBalance: initialAmt,
          color: _selectedColor.value,
        );
      }

      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      _isSaving.value = false;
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

    InputDecoration fieldDecoration({
      String? hintText,
      String? prefixText,
      double hintSize = 13,
    }) {
      return InputDecoration(
        prefixText: prefixText,
        prefixStyle: TextStyle(color: textColor, fontWeight: FontWeight.w600),
        hintText: hintText,
        hintStyle: TextStyle(fontSize: hintSize, color: subtextColor),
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
              widget.isEdit ? 'Edit Dompet' : 'Tambah Dompet Baru',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: textColor,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              widget.isEdit
                  ? 'Ubah nama, jenis, atau tema warna dompet'
                  : 'Kelola sumber dana terpisah seperti tunai, rekening bank, atau e-wallet',
              style: TextStyle(fontSize: 12, color: subtextColor),
            ),
            const SizedBox(height: 18),
            Text(
              'Nama Dompet',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: textColor,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _nameController,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: textColor,
              ),
              decoration: fieldDecoration(
                hintText: 'Misal: BCA Utama, Dompet Fisik, GoPay',
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Jenis Sumber Dana',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: textColor,
              ),
            ),
            const SizedBox(height: 8),
            ValueListenableBuilder<String>(
              valueListenable: _selectedType,
              builder: (_, selectedType, __) {
                return Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _types.map((entry) {
                    final (type, label, iconData) = entry;
                    final isSelected = type == selectedType;
                    final chipContentColor = isSelected
                        ? const Color(0xFF818CF8)
                        : (isDarkMode
                            ? AppColors.textDarkPrimary
                            : const Color(0xFF475569));
                    return GestureDetector(
                      onTap: () => _selectedType.value = type,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? const Color(0xFF4F46E5).withOpacity(0.15)
                              : (isDarkMode
                                  ? AppColors.surfaceDarkHigh
                                  : const Color(0xFFF1F5F9)),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: isSelected
                                ? const Color(0xFF4F46E5)
                                : borderColor,
                            width: isSelected ? 1.5 : 1,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(iconData, size: 15, color: chipContentColor),
                            const SizedBox(width: 6),
                            Text(
                              label,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: isSelected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: chipContentColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                );
              },
            ),
            const SizedBox(height: 14),
            if (!widget.isEdit) ...[
              Text(
                'Saldo Awal',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: textColor,
                ),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _initialBalanceController,
                keyboardType: TextInputType.number,
                inputFormatters: [RupiahInputFormatter()],
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: textColor,
                ),
                decoration: fieldDecoration(
                  prefixText: 'Rp ',
                  hintText: '0',
                ),
              ),
              const SizedBox(height: 14),
            ],
            Text(
              'Warna Identitas',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: textColor,
              ),
            ),
            const SizedBox(height: 8),
            ValueListenableBuilder<String>(
              valueListenable: _selectedColor,
              builder: (_, selectedColor, __) {
                return Row(
                  children: _colors.map((c) {
                    final isSel =
                        selectedColor.toUpperCase() == c.toUpperCase();
                    final colorVal = Color(
                      int.parse(c.replaceAll('#', 'FF'), radix: 16),
                    );
                    return GestureDetector(
                      onTap: () => _selectedColor.value = c,
                      child: Container(
                        margin: const EdgeInsets.only(right: 10),
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: colorVal,
                          shape: BoxShape.circle,
                          border: isSel
                              ? Border.all(color: textColor, width: 3)
                              : null,
                        ),
                        child: isSel
                            ? const Icon(
                                Icons.check,
                                size: 16,
                                color: Colors.white,
                              )
                            : null,
                      ),
                    );
                  }).toList(),
                );
              },
            ),
            const SizedBox(height: 24),
            ValueListenableBuilder<bool>(
              valueListenable: _isSaving,
              builder: (_, saving, __) {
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
                    onPressed: saving ? null : _submit,
                    child: saving
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          )
                        : Text(
                            widget.isEdit ? 'Simpan Perubahan' : 'Buat Dompet',
                            style: const TextStyle(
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
