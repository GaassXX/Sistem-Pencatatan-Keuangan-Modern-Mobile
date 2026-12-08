import 'package:flutter/material.dart';

import '../../constants/app_colors.dart';
import '../../services/api_service.dart';
import '../../utils/category_helper.dart';
import '../../utils/input_formatters.dart';
import '../../utils/saving_helper.dart';

class SavingFormSheet extends StatefulWidget {
  final dynamic existing;

  const SavingFormSheet({
    super.key,
    this.existing,
  });

  bool get isEdit => existing != null;

  @override
  State<SavingFormSheet> createState() => _SavingFormSheetState();
}

class _SavingFormSheetState extends State<SavingFormSheet> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _amtCtrl;
  late final TextEditingController _descCtrl;

  late final ValueNotifier<String?> _selectedCategory;
  late final ValueNotifier<DateTime?> _selectedDate;
  final ValueNotifier<bool> _isSaving = ValueNotifier<bool>(false);

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _nameCtrl = TextEditingController(text: existing?['name']?.toString() ?? '');
    _amtCtrl = TextEditingController(
      text: existing != null
          ? formatRupiahTx(existing['target_amount'])
              .replaceAll('Rp', '')
              .trim()
          : '',
    );
    _descCtrl =
        TextEditingController(text: existing?['description']?.toString() ?? '');

    _selectedCategory = ValueNotifier<String?>(existing?['category']?.toString());

    DateTime? parsedDate;
    if (existing?['target_date'] != null &&
        existing['target_date'].toString().isNotEmpty) {
      parsedDate = DateTime.tryParse(existing['target_date'].toString());
    }
    _selectedDate = ValueNotifier<DateTime?>(parsedDate);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _amtCtrl.dispose();
    _descCtrl.dispose();
    _selectedCategory.dispose();
    _selectedDate.dispose();
    _isSaving.dispose();
    super.dispose();
  }

  Future<void> _pickDate(bool isDark) async {
    final picked = await showDatePicker(
      context: context,
      initialDate:
          _selectedDate.value ?? DateTime.now().add(const Duration(days: 30)),
      firstDate: DateTime.now(),
      lastDate: DateTime(2040),
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: ColorScheme.fromSeed(
            seedColor: AppColors.primaryBrand,
            brightness: isDark ? Brightness.dark : Brightness.light,
          ),
        ),
        child: child!,
      ),
    );
    if (picked != null && mounted) {
      _selectedDate.value = picked;
    }
  }

  Future<void> _submit() async {
    final name = _nameCtrl.text.trim();
    final rawAmt = _amtCtrl.text.replaceAll(RegExp(r'[^0-9]'), '');

    if (name.isEmpty || rawAmt.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Nama dan nominal target wajib diisi'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    _isSaving.value = true;
    try {
      final date = _selectedDate.value;
      await ApiService.createSaving(
        name: name,
        targetAmount: double.parse(rawAmt),
        category: _selectedCategory.value,
        targetDate: date != null
            ? '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}'
            : null,
        description:
            _descCtrl.text.trim().isEmpty ? null : _descCtrl.text.trim(),
      );
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      _isSaving.value = false;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal: $e'),
          backgroundColor: Colors.red,
        ),
      );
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

    return AnimatedPadding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      duration: const Duration(milliseconds: 180),
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.92,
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
                  Icon(
                    widget.isEdit ? Icons.edit_rounded : Icons.savings_rounded,
                    size: 20,
                    color: AppColors.primaryBrand,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    widget.isEdit ? 'Edit Target' : 'Target Tabungan Baru',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: textColor,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: Icon(Icons.close_rounded, color: secondaryText),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _inputLabel('Kategori', isDark),
                    const SizedBox(height: 10),
                    ValueListenableBuilder<String?>(
                      valueListenable: _selectedCategory,
                      builder: (_, selectedCategory, __) {
                        return Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: SavingHelper.categories.map((c) {
                            final sel = selectedCategory == c.value;
                            return GestureDetector(
                              onTap: () => _selectedCategory.value = c.value,
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 160),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: sel
                                      ? AppColors.primaryBrand
                                      : (isDark
                                          ? AppColors.bgDark
                                          : AppColors.bgLight),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: sel
                                        ? AppColors.primaryBrand
                                        : (isDark
                                            ? AppColors.borderDark
                                            : AppColors.borderLight),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      c.icon,
                                      size: 15,
                                      color: sel ? Colors.white : secondaryText,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      c.label,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color:
                                            sel ? Colors.white : secondaryText,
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
                    const SizedBox(height: 20),
                    _inputLabel('Nama Target', isDark),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _nameCtrl,
                      style: TextStyle(color: textColor),
                      decoration:
                          _inputDeco('contoh: Beli Laptop Gaming', isDark),
                    ),
                    const SizedBox(height: 16),
                    _inputLabel('Target Nominal', isDark),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _amtCtrl,
                      keyboardType: TextInputType.number,
                      inputFormatters: [RupiahInputFormatter()],
                      style: TextStyle(color: textColor),
                      decoration: _inputDeco('Rp 0', isDark),
                    ),
                    const SizedBox(height: 16),
                    _inputLabel('Target Tanggal (opsional)', isDark),
                    const SizedBox(height: 8),
                    ValueListenableBuilder<DateTime?>(
                      valueListenable: _selectedDate,
                      builder: (_, selectedDate, __) {
                        return GestureDetector(
                          onTap: () => _pickDate(isDark),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 14,
                            ),
                            decoration: BoxDecoration(
                              color:
                                  isDark ? AppColors.bgDark : AppColors.bgLight,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: isDark
                                    ? AppColors.borderDark
                                    : AppColors.borderLight,
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.calendar_today_rounded,
                                  size: 18,
                                  color: selectedDate != null
                                      ? AppColors.primaryBrand
                                      : secondaryText,
                                ),
                                const SizedBox(width: 10),
                                Text(
                                  selectedDate != null
                                      ? '${selectedDate.day.toString().padLeft(2, '0')}/${selectedDate.month.toString().padLeft(2, '0')}/${selectedDate.year}'
                                      : 'Pilih tanggal target',
                                  style: TextStyle(
                                    color: selectedDate != null
                                        ? textColor
                                        : secondaryText,
                                    fontWeight: selectedDate != null
                                        ? FontWeight.w600
                                        : FontWeight.w400,
                                  ),
                                ),
                                const Spacer(),
                                if (selectedDate != null)
                                  GestureDetector(
                                    onTap: () => _selectedDate.value = null,
                                    child: Icon(
                                      Icons.close_rounded,
                                      size: 18,
                                      color: secondaryText,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 16),
                    _inputLabel('Deskripsi (opsional)', isDark),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _descCtrl,
                      maxLines: 2,
                      style: TextStyle(color: textColor),
                      decoration: _inputDeco('catatan tambahan...', isDark),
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
                              backgroundColor: AppColors.primaryBrand,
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
                                : Text(
                                    widget.isEdit
                                        ? 'Simpan Perubahan'
                                        : 'Buat Target',
                                    style: const TextStyle(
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
