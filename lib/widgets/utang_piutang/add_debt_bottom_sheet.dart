import 'package:flutter/material.dart';

import '../../constants/app_colors.dart';
import '../../utils/date_helper.dart';
import '../../utils/input_formatters.dart';

class AddDebtBottomSheet extends StatefulWidget {
  final int initialTab; // 0 = Utang, 1 = Piutang
  final Future<void> Function({
    required String type,
    required String personName,
    required double amount,
    String? dueDate,
    String? description,
  }) onSubmit;

  const AddDebtBottomSheet({
    super.key,
    required this.initialTab,
    required this.onSubmit,
  });

  @override
  State<AddDebtBottomSheet> createState() => _AddDebtBottomSheetState();
}

class _AddDebtBottomSheetState extends State<AddDebtBottomSheet> {
  static const List<int> _quickAmounts = [50000, 100000, 250000, 500000];

  late final ValueNotifier<String> _selectedTypeNotifier;
  final ValueNotifier<DateTime?> _selectedDueDateNotifier =
      ValueNotifier<DateTime?>(null);

  final _nameController = TextEditingController();
  final _amountController = TextEditingController();
  final _descController = TextEditingController();

  bool _isLoading = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _selectedTypeNotifier = ValueNotifier<String>(
      widget.initialTab == 0 ? 'debt' : 'receivable',
    );
  }

  @override
  void dispose() {
    _selectedTypeNotifier.dispose();
    _selectedDueDateNotifier.dispose();
    _nameController.dispose();
    _amountController.dispose();
    _descController.dispose();
    super.dispose();
  }

  void _applyQuickAmount(int amount) {
    final formatter = RupiahInputFormatter();
    final formatted = formatter.formatEditUpdate(
      _amountController.value,
      TextEditingValue(text: amount.toString()),
    );
    _amountController.value = formatted;
  }

  Future<void> _pickDueDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDueDateNotifier.value ?? now.add(const Duration(days: 7)),
      firstDate: now,
      lastDate: DateTime(now.year + 5),
    );
    if (picked != null) {
      _selectedDueDateNotifier.value = picked;
    }
  }

  Future<void> _handleSave() async {
    final name = _nameController.text.trim();
    final amountText =
        _amountController.text.replaceAll('.', '').replaceAll(',', '').trim();
    final amount = double.tryParse(amountText) ?? 0.0;

    if (name.isEmpty) {
      setState(() => _errorMessage = 'Nama pihak wajib diisi');
      return;
    }
    if (amount <= 0) {
      setState(() => _errorMessage = 'Nominal harus lebih dari 0');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final dueDate = _selectedDueDateNotifier.value;
      final dueDateStr = dueDate != null
          ? '${dueDate.year.toString().padLeft(4, '0')}-${dueDate.month.toString().padLeft(2, '0')}-${dueDate.day.toString().padLeft(2, '0')}'
          : null;

      await widget.onSubmit(
        type: _selectedTypeNotifier.value,
        personName: name,
        amount: amount,
        dueDate: dueDateStr,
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

  InputDecoration _fieldDeco({
    required bool isDark,
    required String hint,
    required IconData icon,
    String? prefixText,
  }) {
    final fill = isDark ? AppColors.bgDark : const Color(0xFFF8FAFC);
    final border = isDark ? AppColors.borderDark : const Color(0xFFE2E8F0);
    final muted = isDark ? AppColors.textDarkSecondary : AppColors.textSecondary;

    return InputDecoration(
      hintText: hint,
      prefixText: prefixText,
      prefixStyle: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w700,
        color: isDark ? AppColors.textDarkPrimary : AppColors.textPrimary,
      ),
      prefixIcon: Icon(icon, size: 19, color: muted),
      filled: true,
      fillColor: fill,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.primaryBrand, width: 1.5),
      ),
    );
  }

  Widget _fieldLabel(String label, bool isDark) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          color: isDark ? AppColors.textDarkSecondary : AppColors.textSecondary,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.surfaceDark : Colors.white;
    final textColor =
        isDark ? AppColors.textDarkPrimary : AppColors.textPrimary;
    final mutedColor =
        isDark ? AppColors.textDarkSecondary : AppColors.textSecondary;
    final borderColor =
        isDark ? AppColors.borderDark : const Color(0xFFE2E8F0);

    return Container(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 12,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Handle bar
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: mutedColor.withOpacity(0.3),
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Header Modern
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: AppColors.primaryBrand.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: const Icon(
                    Icons.handshake_rounded,
                    color: AppColors.primaryBrand,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Catat Komitmen Baru',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: textColor,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Kelola catatan utang & piutang secara rapi',
                        style: TextStyle(
                          fontSize: 12,
                          color: mutedColor,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: Icon(Icons.close_rounded, size: 22, color: mutedColor),
                ),
              ],
            ),
            const SizedBox(height: 18),

            ValueListenableBuilder<String>(
              valueListenable: _selectedTypeNotifier,
              builder: (context, selectedType, _) {
                final isDebt = selectedType == 'debt';
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Segmented Toggle Modern 2 Kolom
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: isDark
                            ? AppColors.bgDark
                            : const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: borderColor),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: _TypeSegmentButton(
                              title: 'Utang',
                              subtitle: 'Saya berutang',
                              icon: Icons.north_east_rounded,
                              selected: isDebt,
                              activeColor: AppColors.primaryBrand,
                              isDark: isDark,
                              onTap: () =>
                                  _selectedTypeNotifier.value = 'debt',
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: _TypeSegmentButton(
                              title: 'Piutang',
                              subtitle: 'Tagihan saya',
                              icon: Icons.south_west_rounded,
                              selected: !isDebt,
                              activeColor: AppColors.primaryBrand,
                              isDark: isDark,
                              onTap: () =>
                                  _selectedTypeNotifier.value = 'receivable',
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    if (_errorMessage != null)
                      Container(
                        margin: const EdgeInsets.only(bottom: 14),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.expense.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: AppColors.expense.withOpacity(0.3),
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
                                  color: AppColors.expense,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                    // Nama Pihak
                    _fieldLabel(
                      isDebt ? 'Nama Pemberi Pinjaman' : 'Nama Peminjam',
                      isDark,
                    ),
                    TextField(
                      controller: _nameController,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: textColor,
                      ),
                      decoration: _fieldDeco(
                        isDark: isDark,
                        hint: isDebt
                            ? 'Contoh: SPayLater, Budi'
                            : 'Contoh: Ahmad, Rian',
                        icon: Icons.person_outline_rounded,
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Nominal + Quick Chips
                    _fieldLabel('Nominal', isDark),
                    TextField(
                      controller: _amountController,
                      keyboardType: TextInputType.number,
                      inputFormatters: [RupiahInputFormatter()],
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: textColor,
                      ),
                      decoration: _fieldDeco(
                        isDark: isDark,
                        hint: '0',
                        icon: Icons.payments_outlined,
                        prefixText: 'Rp ',
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: _quickAmounts.map((amt) {
                        final label = '${amt ~/ 1000}rb';
                        return GestureDetector(
                          onTap: () => _applyQuickAmount(amt),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? AppColors.bgDark
                                  : const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: borderColor),
                            ),
                            child: Text(
                              'Rp $label',
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.primaryBrand,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 14),

                    // Tanggal Jatuh Tempo
                    _fieldLabel('Tanggal Jatuh Tempo (opsional)', isDark),
                    ValueListenableBuilder<DateTime?>(
                      valueListenable: _selectedDueDateNotifier,
                      builder: (context, selectedDueDate, _) {
                        return InkWell(
                          onTap: _pickDueDate,
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 13,
                            ),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? AppColors.bgDark
                                  : const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: borderColor),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.calendar_today_rounded,
                                  size: 18,
                                  color: selectedDueDate != null
                                      ? AppColors.primaryBrand
                                      : mutedColor,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    selectedDueDate != null
                                        ? '${selectedDueDate.day} ${fullMonthName(selectedDueDate.month)} ${selectedDueDate.year}'
                                        : 'Pilih tanggal jatuh tempo',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: selectedDueDate != null
                                          ? FontWeight.w600
                                          : FontWeight.w400,
                                      color: selectedDueDate != null
                                          ? textColor
                                          : mutedColor,
                                    ),
                                  ),
                                ),
                                if (selectedDueDate != null)
                                  GestureDetector(
                                    onTap: () =>
                                        _selectedDueDateNotifier.value = null,
                                    child: Icon(
                                      Icons.close_rounded,
                                      size: 18,
                                      color: mutedColor,
                                    ),
                                  )
                                else
                                  Icon(
                                    Icons.chevron_right_rounded,
                                    size: 18,
                                    color: mutedColor,
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 14),

                    // Keterangan
                    _fieldLabel('Keterangan (opsional)', isDark),
                    TextField(
                      controller: _descController,
                      maxLines: 2,
                      style: TextStyle(fontSize: 14, color: textColor),
                      decoration: _fieldDeco(
                        isDark: isDark,
                        hint: 'Tambahkan catatan singkat...',
                        icon: Icons.notes_rounded,
                      ),
                    ),
                    const SizedBox(height: 22),

                    // Tombol Simpan
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton.icon(
                        onPressed: _isLoading ? null : _handleSave,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primaryBrand,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon: _isLoading
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.check_rounded, size: 20),
                        label: Text(
                          isDebt ? 'Simpan Utang' : 'Simpan Piutang',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _TypeSegmentButton extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final Color activeColor;
  final bool isDark;
  final VoidCallback onTap;

  const _TypeSegmentButton({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.selected,
    required this.activeColor,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final titleColor = selected
        ? Colors.white
        : (isDark ? AppColors.textDarkPrimary : AppColors.textPrimary);
    final subColor = selected
        ? Colors.white.withOpacity(0.85)
        : (isDark ? AppColors.textDarkSecondary : AppColors.textSecondary);

    return Material(
      color: selected ? activeColor : Colors.transparent,
      borderRadius: BorderRadius.circular(11),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(11),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 17, color: titleColor),
              const SizedBox(width: 7),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: titleColor,
                      ),
                    ),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10.5,
                        color: subColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
