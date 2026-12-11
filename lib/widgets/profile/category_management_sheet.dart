import 'package:flutter/material.dart';

import '../../constants/app_colors.dart';
import '../../services/api_service.dart';
import '../../utils/category_helper.dart';
import 'category_form_dialog.dart';

class CategoryManagementSheet extends StatefulWidget {
  final bool isDarkMode;
  final Color cardColor;
  final Color primaryText;
  final Color secondaryText;
  final Color limeColor;
  final Color softLime;

  const CategoryManagementSheet({
    super.key,
    required this.isDarkMode,
    required this.cardColor,
    required this.primaryText,
    required this.secondaryText,
    required this.limeColor,
    required this.softLime,
  });

  @override
  State<CategoryManagementSheet> createState() =>
      _CategoryManagementSheetState();
}

class _CategoryManagementSheetState extends State<CategoryManagementSheet> {
  final ValueNotifier<int> _selectedTab = ValueNotifier<int>(0);
  bool _loading = true;
  List<dynamic> _expenseCategories = [];
  List<dynamic> _incomeCategories = [];

  @override
  void initState() {
    super.initState();
    _fetchCategories();
  }

  @override
  void dispose() {
    _selectedTab.dispose();
    super.dispose();
  }

  Future<void> _fetchCategories() async {
    setState(() => _loading = true);
    try {
      final results = await Future.wait([
        ApiService.getCategories('expense'),
        ApiService.getCategories('income'),
      ]);
      if (!mounted) return;
      setState(() {
        _expenseCategories = results[0];
        _incomeCategories = results[1];
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  Future<void> _openCategoryForm([dynamic category]) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => CategoryFormDialog(
        existingCategory: category,
        initialType: _selectedTab.value == 0 ? 'expense' : 'income',
        isDarkMode: widget.isDarkMode,
        cardColor: widget.cardColor,
        primaryText: widget.primaryText,
        secondaryText: widget.secondaryText,
        limeColor: widget.limeColor,
        softLime: widget.softLime,
      ),
    );
    if (saved == true) {
      _fetchCategories();
    }
  }

  void _confirmDeleteCategory(dynamic category) {
    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: widget.cardColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            'Hapus Kategori?',
            style: TextStyle(
              color: widget.primaryText,
              fontWeight: FontWeight.w800,
            ),
          ),
          content: Text(
            'Kategori "${category['name']}" akan dihapus secara permanen.',
            style: TextStyle(color: widget.secondaryText),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(
                'Batal',
                style: TextStyle(color: widget.secondaryText),
              ),
            ),
            TextButton(
              onPressed: () async {
                Navigator.pop(dialogContext);
                try {
                  final rawId = category['id'];
                  final int catId =
                      rawId is int ? rawId : int.parse(rawId.toString());
                  await ApiService.deleteCategory(catId);
                  _fetchCategories();
                } catch (e) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Gagal menghapus: $e')),
                    );
                  }
                }
              },
              child: const Text(
                'Hapus',
                style: TextStyle(
                  color: Colors.redAccent,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.75,
      minChildSize: 0.5,
      maxChildSize: 0.9,
      expand: false,
      builder: (context, scrollController) {
        return Container(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 5,
                  decoration: BoxDecoration(
                    color: widget.secondaryText.withOpacity(0.3),
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Kategori Transaksi',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: widget.primaryText,
                    ),
                  ),
                  IconButton(
                    onPressed: () => _openCategoryForm(),
                    icon: Icon(
                      Icons.add_circle_rounded,
                      color: widget.isDarkMode
                          ? widget.limeColor
                          : const Color(0xFF172033),
                      size: 28,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ValueListenableBuilder<int>(
                valueListenable: _selectedTab,
                builder: (_, selectedTab, __) {
                  return Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: widget.isDarkMode
                          ? AppColors.surfaceDarkHigh
                          : const Color(0xFFF1F4F9),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: _CategoryTabButton(
                            label: 'Pengeluaran',
                            selected: selectedTab == 0,
                            cardColor: widget.cardColor,
                            primaryText: widget.primaryText,
                            secondaryText: widget.secondaryText,
                            onTap: () => _selectedTab.value = 0,
                          ),
                        ),
                        Expanded(
                          child: _CategoryTabButton(
                            label: 'Pemasukan',
                            selected: selectedTab == 1,
                            cardColor: widget.cardColor,
                            primaryText: widget.primaryText,
                            secondaryText: widget.secondaryText,
                            onTap: () => _selectedTab.value = 1,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: 16),
              Expanded(
                child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : ValueListenableBuilder<int>(
                        valueListenable: _selectedTab,
                        builder: (_, selectedTab, __) {
                          final list = selectedTab == 0
                              ? _expenseCategories
                              : _incomeCategories;

                          if (list.isEmpty) {
                            return Center(
                              child: Text(
                                'Belum ada kategori.',
                                style: TextStyle(color: widget.secondaryText),
                              ),
                            );
                          }

                          return ListView.builder(
                            controller: scrollController,
                            itemCount: list.length,
                            itemBuilder: (context, i) {
                              final item = list[i];
                              final name = item['name']?.toString() ?? '-';
                              final isGlobal = item['is_global'] == true;
                              final catIcon = categoryIconFromName(
                                item['icon']?.toString(),
                                fallbackCategoryName: name,
                              );
                              final catColor = categoryColorFromHex(
                                item['color']?.toString(),
                                fallbackCategoryName: name,
                              );
                              return Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: widget.isDarkMode
                                      ? AppColors.surfaceDarkHigh
                                      : const Color(0xFFF8FAFC),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: widget.isDarkMode
                                        ? AppColors.borderDark
                                        : AppColors.borderLight,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 40,
                                      height: 40,
                                      decoration: BoxDecoration(
                                        color: catColor.withOpacity(
                                          widget.isDarkMode ? 0.22 : 0.14,
                                        ),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Icon(
                                        catIcon,
                                        color: catColor,
                                        size: 21,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            name,
                                            style: TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w700,
                                              color: widget.primaryText,
                                            ),
                                          ),
                                          if (isGlobal) ...[
                                            const SizedBox(height: 2),
                                            Text(
                                              'Kategori Bawaan FinChat',
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w500,
                                                color: widget.secondaryText,
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                    if (isGlobal)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: widget.isDarkMode
                                              ? AppColors.primaryBrand
                                                  .withOpacity(0.22)
                                              : AppColors.brandBlueLight,
                                          borderRadius:
                                              BorderRadius.circular(20),
                                        ),
                                        child: Text(
                                          'Bawaan',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: widget.isDarkMode
                                                ? const Color(0xFFA5B4FC)
                                                : AppColors.primaryBrand,
                                          ),
                                        ),
                                      )
                                    else ...[
                                      IconButton(
                                        onPressed: () =>
                                            _openCategoryForm(item),
                                        icon: const Icon(
                                          Icons.edit_outlined,
                                          size: 20,
                                          color: AppColors.primaryBrand,
                                        ),
                                        tooltip: 'Edit Kategori',
                                      ),
                                      IconButton(
                                        onPressed: () =>
                                            _confirmDeleteCategory(item),
                                        icon: const Icon(
                                          Icons.delete_outline_rounded,
                                          size: 20,
                                          color: AppColors.expense,
                                        ),
                                        tooltip: 'Hapus Kategori',
                                      ),
                                    ],
                                  ],
                                ),
                              );
                            },
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _CategoryTabButton extends StatelessWidget {
  final String label;
  final bool selected;
  final Color cardColor;
  final Color primaryText;
  final Color secondaryText;
  final VoidCallback onTap;

  const _CategoryTabButton({
    required this.label,
    required this.selected,
    required this.cardColor,
    required this.primaryText,
    required this.secondaryText,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: selected ? cardColor : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: selected ? primaryText : secondaryText,
          ),
        ),
      ),
    );
  }
}
