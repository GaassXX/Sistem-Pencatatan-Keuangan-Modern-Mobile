import 'package:flutter/material.dart';

import '../../constants/app_colors.dart';
import '../../services/api_service.dart';
import '../../utils/category_helper.dart';
import '../../utils/input_formatters.dart';

enum SetBudgetResult { saved, deleted }

class SetBudgetSheet extends StatefulWidget {
  final dynamic existingBudget;
  final List<dynamic> expenseCategories;

  const SetBudgetSheet({
    super.key,
    this.existingBudget,
    required this.expenseCategories,
  });

  bool get isEdit => existingBudget != null;

  @override
  State<SetBudgetSheet> createState() => _SetBudgetSheetState();
}

class _SetBudgetSheetState extends State<SetBudgetSheet> {
  late final TextEditingController _amountCtrl;
  late final ValueNotifier<int?> _selectedCatId;
  final ValueNotifier<bool> _isBusy = ValueNotifier<bool>(false);

  @override
  void initState() {
    super.initState();
    final existing = widget.existingBudget;
    _amountCtrl = TextEditingController(
      text: existing != null
          ? amountValue(existing['limit_amount'])
              .round()
              .toString()
              .replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.')
          : '',
    );

    int? initialCatId;
    if (existing?['category_id'] is int) {
      initialCatId = existing['category_id'] as int;
    } else if (existing?['category_id'] != null) {
      initialCatId = int.tryParse(existing['category_id'].toString());
    } else if (widget.expenseCategories.isNotEmpty) {
      final firstId = widget.expenseCategories.first['id'];
      initialCatId =
          firstId is int ? firstId : int.tryParse(firstId.toString());
    }
    _selectedCatId = ValueNotifier<int?>(initialCatId);
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _selectedCatId.dispose();
    _isBusy.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final catId = _selectedCatId.value;
    if (catId == null) return;

    final rawAmt =
        _amountCtrl.text.replaceAll('.', '').replaceAll(',', '').trim();
    final val = double.tryParse(rawAmt);
    if (val == null || val <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nominal batas harus lebih dari 0')),
      );
      return;
    }

    _isBusy.value = true;
    try {
      await ApiService.setBudget(
        categoryId: catId,
        limitAmount: val,
        period: 'monthly',
      );
      if (!mounted) return;
      Navigator.pop(context, SetBudgetResult.saved);
    } catch (e) {
      if (!mounted) return;
      _isBusy.value = false;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal menyimpan anggaran: $e')),
      );
    }
  }

  Future<void> _confirmDelete() async {
    final existing = widget.existingBudget;
    if (existing == null) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Hapus Batas Anggaran?'),
        content: Text(
          'Hapus batas budget kategori "${existing['category_name']}"?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(d, true),
            child: const Text('Hapus', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;
    _isBusy.value = true;
    try {
      final rawId = existing['id'];
      final int budgetId =
          rawId is num ? rawId.toInt() : int.parse(rawId.toString());
      await ApiService.deleteBudget(budgetId);
      if (!mounted) return;
      Navigator.pop(context, SetBudgetResult.deleted);
    } catch (e) {
      if (!mounted) return;
      _isBusy.value = false;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal menghapus anggaran: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? AppColors.surfaceDark : AppColors.surfaceLight;

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(
                    widget.isEdit
                        ? Icons.edit_rounded
                        : Icons.pie_chart_rounded,
                    size: 20,
                    color: AppColors.primaryBrand,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    widget.isEdit
                        ? 'Edit Batas Anggaran'
                        : 'Buat Batas Anggaran',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Text(
            'Pilih Kategori Pengeluaran',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              border: Border.all(
                color: isDark ? AppColors.borderDark : AppColors.borderLight,
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: ValueListenableBuilder<int?>(
              valueListenable: _selectedCatId,
              builder: (_, selectedCatId, __) {
                return DropdownButtonHideUnderline(
                  child: DropdownButton<int>(
                    value: selectedCatId,
                    isExpanded: true,
                    dropdownColor: cardBg,
                    items: widget.expenseCategories
                        .map<DropdownMenuItem<int>>((cat) {
                      final rawId = cat['id'];
                      final int catId = rawId is int
                          ? rawId
                          : int.parse(rawId.toString());
                      return DropdownMenuItem<int>(
                        value: catId,
                        child: Text(cat['name'].toString()),
                      );
                    }).toList(),
                    onChanged: widget.isEdit
                        ? null
                        : (val) => _selectedCatId.value = val,
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Batas Maksimal Bulanan (Rp)',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _amountCtrl,
            keyboardType: TextInputType.number,
            inputFormatters: [RupiahInputFormatter()],
            decoration: InputDecoration(
              prefixText: 'Rp ',
              hintText: 'Contoh: 1.000.000',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
          const SizedBox(height: 22),
          ValueListenableBuilder<bool>(
            valueListenable: _isBusy,
            builder: (_, busy, __) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryBrand,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: busy ? null : _save,
                      child: busy
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : const Text(
                              'Simpan Anggaran',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                    ),
                  ),
                  if (widget.isEdit) ...[
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: TextButton.icon(
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.expense,
                        ),
                        onPressed: busy ? null : _confirmDelete,
                        icon: const Icon(Icons.delete_outline, size: 18),
                        label: const Text('Hapus Batas Anggaran Ini'),
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
