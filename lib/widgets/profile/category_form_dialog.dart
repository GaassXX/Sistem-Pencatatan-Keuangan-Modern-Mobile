import 'package:flutter/material.dart';

import '../../constants/app_colors.dart';
import '../../services/api_service.dart';

/// Dialog tunggal untuk Tambah dan Edit Kategori Transaksi.
/// Mengembalikan `true` saat penyimpanan berhasil.
class CategoryFormDialog extends StatefulWidget {
  final dynamic existingCategory;
  final String initialType;
  final bool isDarkMode;
  final Color cardColor;
  final Color primaryText;
  final Color secondaryText;
  final Color limeColor;
  final Color softLime;

  const CategoryFormDialog({
    super.key,
    this.existingCategory,
    required this.initialType,
    required this.isDarkMode,
    required this.cardColor,
    required this.primaryText,
    required this.secondaryText,
    required this.limeColor,
    required this.softLime,
  });

  bool get isEdit => existingCategory != null;

  @override
  State<CategoryFormDialog> createState() => _CategoryFormDialogState();
}

class _CategoryFormDialogState extends State<CategoryFormDialog> {
  late final TextEditingController _nameController;
  late final ValueNotifier<String> _categoryType;
  final ValueNotifier<bool> _isSaving = ValueNotifier<bool>(false);

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(
      text: widget.existingCategory?['name']?.toString() ?? '',
    );
    _categoryType = ValueNotifier<String>(
      widget.existingCategory?['type']?.toString() ?? widget.initialType,
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _categoryType.dispose();
    _isSaving.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;

    _isSaving.value = true;
    try {
      if (widget.isEdit) {
        final rawId = widget.existingCategory['id'];
        final int catId = rawId is int ? rawId : int.parse(rawId.toString());
        await ApiService.updateCategory(
          catId,
          name: name,
          type: _categoryType.value,
        );
      } else {
        await ApiService.createCategory(
          name: name,
          type: _categoryType.value,
        );
      }
      if (mounted) {
        Navigator.pop(context, true);
      }
    } catch (e) {
      _isSaving.value = false;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: widget.cardColor,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Text(
        widget.isEdit ? 'Edit Kategori' : 'Tambah Kategori Baru',
        style: TextStyle(
          color: widget.primaryText,
          fontWeight: FontWeight.w800,
          fontSize: 18,
        ),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Tipe Kategori',
            style: TextStyle(
              fontSize: 12,
              color: widget.secondaryText,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          ValueListenableBuilder<String>(
            valueListenable: _categoryType,
            builder: (_, selectedType, __) {
              return Row(
                children: [
                  Expanded(
                    child: ChoiceChip(
                      label: const Text('Pengeluaran'),
                      selected: selectedType == 'expense',
                      selectedColor: widget.softLime,
                      onSelected: (val) {
                        if (val) _categoryType.value = 'expense';
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ChoiceChip(
                      label: const Text('Pemasukan'),
                      selected: selectedType == 'income',
                      selectedColor: widget.softLime,
                      onSelected: (val) {
                        if (val) _categoryType.value = 'income';
                      },
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          Text(
            'Nama Kategori',
            style: TextStyle(
              fontSize: 12,
              color: widget.secondaryText,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _nameController,
            style: TextStyle(color: widget.primaryText),
            decoration: InputDecoration(
              hintText: widget.isEdit
                  ? 'Nama Kategori'
                  : 'Contoh: Olahraga, Bonus...',
              hintStyle:
                  TextStyle(color: widget.secondaryText.withOpacity(0.6)),
              filled: true,
              fillColor: widget.isDarkMode
                  ? AppColors.surfaceDarkHigh
                  : const Color(0xFFF1F4F9),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text('Batal', style: TextStyle(color: widget.secondaryText)),
        ),
        ValueListenableBuilder<bool>(
          valueListenable: _isSaving,
          builder: (_, saving, __) {
            return ElevatedButton(
              onPressed: saving ? null : _save,
              style: ElevatedButton.styleFrom(
                backgroundColor: widget.isDarkMode
                    ? widget.limeColor
                    : const Color(0xFF172033),
                foregroundColor: widget.isDarkMode
                    ? const Color(0xFF172033)
                    : Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text(
                      'Simpan',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
            );
          },
        ),
      ],
    );
  }
}
