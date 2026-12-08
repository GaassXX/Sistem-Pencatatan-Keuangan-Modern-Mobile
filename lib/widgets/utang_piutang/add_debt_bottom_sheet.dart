import 'package:flutter/material.dart';

import '../../constants/app_colors.dart';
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

  Future<void> _pickDueDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: now.add(const Duration(days: 7)),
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

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final textColor =
        isDark ? AppColors.textDarkPrimary : AppColors.textPrimary;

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
                  'Catat Komitmen Baru',
                  style: TextStyle(
                    fontSize: 16,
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
            const SizedBox(height: 14),
            ValueListenableBuilder<String>(
              valueListenable: _selectedTypeNotifier,
              builder: (context, selectedType, _) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: ChoiceChip(
                            label: const Center(
                              child: Text('Utang (Saya Berutang)'),
                            ),
                            selected: selectedType == 'debt',
                            selectedColor: const Color(0xFF5B4DFF),
                            labelStyle: TextStyle(
                              color: selectedType == 'debt'
                                  ? Colors.white
                                  : textColor,
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                            ),
                            onSelected: (val) {
                              if (val) _selectedTypeNotifier.value = 'debt';
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ChoiceChip(
                            label: const Center(
                              child: Text('Piutang (Tagihan Saya)'),
                            ),
                            selected: selectedType == 'receivable',
                            selectedColor: const Color(0xFF5B4DFF),
                            labelStyle: TextStyle(
                              color: selectedType == 'receivable'
                                  ? Colors.white
                                  : textColor,
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                            ),
                            onSelected: (val) {
                              if (val) {
                                _selectedTypeNotifier.value = 'receivable';
                              }
                            },
                          ),
                        ),
                      ],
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
                            const Icon(
                              Icons.error_outline,
                              color: Colors.red,
                              size: 16,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _errorMessage!,
                                style: const TextStyle(
                                  color: Colors.red,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    TextField(
                      controller: _nameController,
                      decoration: InputDecoration(
                        labelText: selectedType == 'debt'
                            ? 'Nama Pemberi Pinjaman'
                            : 'Nama Peminjam',
                        hintText: selectedType == 'debt'
                            ? 'Contoh: SPayLater, Budi'
                            : 'Contoh: Ahmad, Rian',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _amountController,
              keyboardType: TextInputType.number,
              inputFormatters: [RupiahInputFormatter()],
              decoration: InputDecoration(
                labelText: 'Nominal (Rp)',
                hintText: 'Contoh: 50.000',
                prefixText: 'Rp ',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 12),
            ValueListenableBuilder<DateTime?>(
              valueListenable: _selectedDueDateNotifier,
              builder: (context, selectedDueDate, _) {
                return InkWell(
                  onTap: _pickDueDate,
                  borderRadius: BorderRadius.circular(12),
                  child: InputDecorator(
                    decoration: InputDecoration(
                      labelText: 'Tanggal Jatuh Tempo',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      suffixIcon:
                          const Icon(Icons.calendar_today_outlined, size: 18),
                    ),
                    child: Text(
                      selectedDueDate != null
                          ? '${selectedDueDate.day} / ${selectedDueDate.month} / ${selectedDueDate.year}'
                          : 'Pilih tanggal (opsional)',
                      style: TextStyle(
                        color:
                            selectedDueDate != null ? textColor : Colors.grey,
                      ),
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _descController,
              decoration: InputDecoration(
                labelText: 'Keterangan (Opsional)',
                hintText: 'Contoh: Beli Barang Elektronik',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _handleSave,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF5B4DFF),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: _isLoading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : const Text(
                        'Simpan Komitmen',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
