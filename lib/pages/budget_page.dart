import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import '../services/api_service.dart';
import '../widgets/budget/budget_category_card.dart';
import '../widgets/budget/budget_empty_state.dart';
import '../widgets/budget/budget_summary_card.dart';
import '../widgets/budget/budget_tips_card.dart';
import '../widgets/budget/set_budget_sheet.dart';

class BudgetPage extends StatefulWidget {
  const BudgetPage({super.key});

  @override
  State<BudgetPage> createState() => _BudgetPageState();
}

class _BudgetPageState extends State<BudgetPage> {
  static const List<String> _monthNames = [
    '',
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];

  final ValueNotifier<bool> _showTips = ValueNotifier<bool>(true);

  Map<String, dynamic> _summary = {};
  List<dynamic> _budgets = [];
  List<dynamic> _expenseCategories = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _showTips.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    try {
      final results = await Future.wait([
        ApiService.getBudgets(),
        ApiService.getCategories('expense'),
      ]);
      final res = results[0] as Map<String, dynamic>;
      final cats = results[1] as List<dynamic>;

      if (!mounted) return;
      setState(() {
        _summary = res['summary'] is Map<String, dynamic>
            ? res['summary'] as Map<String, dynamic>
            : {};
        _budgets = res['budgets'] is List ? res['budgets'] as List : [];
        _expenseCategories = cats;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal memuat anggaran: $e')),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _showSetBudgetDialog([dynamic existingBudget]) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? AppColors.surfaceDark : AppColors.surfaceLight;

    final result = await showModalBottomSheet<SetBudgetResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => SetBudgetSheet(
        existingBudget: existingBudget,
        expenseCategories: _expenseCategories,
      ),
    );

    if (result == null || !mounted) return;
    await _loadData();
    if (!mounted) return;
    if (result == SetBudgetResult.saved) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Batas anggaran berhasil disimpan!')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final now = DateTime.now();
    final monthName = _monthNames[now.month];
    final textColor =
        isDark ? AppColors.textDarkPrimary : AppColors.textPrimary;
    final subTextColor =
        isDark ? AppColors.textDarkSecondary : AppColors.textSecondary;

    return Scaffold(
      backgroundColor: isDark ? AppColors.bgDark : AppColors.bgLight,
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : RefreshIndicator(
                onRefresh: _loadData,
                child: CustomScrollView(
                  slivers: [
                    SliverToBoxAdapter(
                      child: _BudgetHeader(
                        monthLabel: '$monthName ${now.year}',
                        isDark: isDark,
                        textColor: textColor,
                        subTextColor: subTextColor,
                        onBack: () => Navigator.maybePop(context),
                        onAdd: _showSetBudgetDialog,
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: BudgetSummaryCard(
                        summary: _summary,
                        monthName: monthName,
                        isDark: isDark,
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Kategori Anggaran',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: textColor,
                              ),
                            ),
                            Text(
                              '${_budgets.length} Pos Aktif',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: subTextColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (_budgets.isEmpty)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: BudgetEmptyState(
                            isDark: isDark,
                            onCreateBudget: _showSetBudgetDialog,
                          ),
                        ),
                      )
                    else
                      SliverPadding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        sliver: SliverList(
                          delegate: SliverChildBuilderDelegate(
                            (context, index) {
                              final budget = _budgets[index];
                              return BudgetCategoryCard(
                                budget: budget,
                                isDark: isDark,
                                onEdit: () => _showSetBudgetDialog(budget),
                              );
                            },
                            childCount: _budgets.length,
                          ),
                        ),
                      ),
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: ValueListenableBuilder<bool>(
                          valueListenable: _showTips,
                          builder: (_, showTips, __) {
                            if (!showTips) {
                              return const SizedBox(height: 24);
                            }
                            return BudgetTipsCard(
                              budgets: _budgets,
                              onAdjustBudget: _showSetBudgetDialog,
                              onDismiss: () => _showTips.value = false,
                            );
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

class _BudgetHeader extends StatelessWidget {
  final String monthLabel;
  final bool isDark;
  final Color textColor;
  final Color subTextColor;
  final VoidCallback onBack;
  final VoidCallback onAdd;

  const _BudgetHeader({
    required this.monthLabel,
    required this.isDark,
    required this.textColor,
    required this.subTextColor,
    required this.onBack,
    required this.onAdd,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: Row(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onBack,
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: isDark
                    ? AppColors.surfaceDarkHigh
                    : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.arrow_back_ios_new_rounded,
                size: 18,
                color: textColor,
              ),
            ),
          ),
          Expanded(
            child: Column(
              children: [
                Text(
                  'Anggaran Bulan Ini',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: textColor,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  monthLabel,
                  style: TextStyle(fontSize: 12, color: subTextColor),
                ),
              ],
            ),
          ),
          InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: onAdd,
            child: Container(
              width: 40,
              height: 40,
              decoration: const BoxDecoration(
                color: AppColors.primaryBrand,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.add, color: Colors.white, size: 22),
            ),
          ),
        ],
      ),
    );
  }
}
