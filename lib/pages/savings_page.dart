import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import '../models/wallet.dart';
import '../services/api_service.dart';
import '../utils/saving_helper.dart';
import '../widgets/savings/saving_card.dart';
import '../widgets/savings/saving_deposit_sheet.dart';
import '../widgets/savings/saving_form_sheet.dart';
import '../widgets/savings/saving_history_sheet.dart';
import '../widgets/savings/savings_summary_card.dart';

class SavingsPage extends StatefulWidget {
  const SavingsPage({super.key});

  @override
  State<SavingsPage> createState() => _SavingsPageState();
}

class _SavingsPageState extends State<SavingsPage>
    with SingleTickerProviderStateMixin {
  static const List<String> _filterLabels = ['Semua', 'Berjalan', 'Tercapai'];

  final ValueNotifier<int> _filterIndex = ValueNotifier<int>(0);
  late final AnimationController _animController;
  late final Animation<double> _fadeAnim;

  List<dynamic> _savings = [];
  List<Wallet> _wallets = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    );
    _fadeAnim = CurvedAnimation(parent: _animController, curve: Curves.easeOut);
    _loadSavings();
  }

  @override
  void dispose() {
    _filterIndex.dispose();
    _animController.dispose();
    super.dispose();
  }

  Future<void> _loadSavings() async {
    setState(() => _loading = true);
    try {
      final data = await ApiService.getSavings();
      final List<Wallet> loadedWallets = [];
      try {
        final walletRes = await ApiService.getWallets();
        final rawWallets = walletRes['wallets'] as List? ?? [];
        for (final item in rawWallets) {
          if (item is Map<String, dynamic>) {
            loadedWallets.add(Wallet.fromJson(item));
          }
        }
      } catch (_) {}

      if (!mounted) return;
      setState(() {
        _savings = data;
        _wallets = loadedWallets;
        _loading = false;
      });
      _animController.forward(from: 0);
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal memuat data: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _showAddSavingSheet([dynamic existing]) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => SavingFormSheet(existing: existing),
    );

    if (saved == true && mounted) {
      await _loadSavings();
    }
  }

  Future<void> _showDepositSheet(dynamic saving) async {
    final deposited = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => SavingDepositSheet(
        saving: saving,
        wallets: _wallets,
      ),
    );

    if (deposited == true && mounted) {
      await _loadSavings();
    }
  }

  Future<void> _showHistorySheet(dynamic saving) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => SavingHistorySheet(saving: saving),
    );
  }

  Future<void> _confirmDelete(dynamic saving) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? AppColors.surfaceDark : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text(
          'Hapus Target?',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        content: Text(
          'Target "${saving['name']}" dan semua riwayat setorannya akan dihapus permanen.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              'Batal',
              style: TextStyle(
                color: isDark
                    ? AppColors.textDarkSecondary
                    : AppColors.textSecondary,
              ),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Hapus',
              style: TextStyle(color: Colors.red, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    try {
      final rawId = saving['id'];
      final int savingId =
          rawId is num ? rawId.toInt() : int.parse(rawId.toString());
      await ApiService.deleteSaving(savingId);
      if (!mounted) return;
      await _loadSavings();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal hapus: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final summarySliver = SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        child: SavingsSummaryCard(
          totalCollected: SavingHelper.totalCollected(_savings),
          totalTarget: SavingHelper.totalTarget(_savings),
          overallProgress: SavingHelper.overallProgress(_savings),
          activeCount: SavingHelper.activeCount(_savings),
          completedCount: SavingHelper.completedCount(_savings),
        ),
      ),
    );

    return Scaffold(
      backgroundColor: isDark ? AppColors.bgDark : AppColors.bgLight,
      appBar: AppBar(
        backgroundColor: isDark ? AppColors.surfaceDark : Colors.white,
        elevation: 0,
        centerTitle: true,
        title: Text(
          'Target Tabungan',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 20,
            color: isDark ? AppColors.textDarkPrimary : AppColors.textPrimary,
          ),
        ),
        actions: [
          IconButton(
            onPressed: _loadSavings,
            icon: Icon(
              Icons.refresh_rounded,
              color: isDark
                  ? AppColors.textDarkSecondary
                  : AppColors.textSecondary,
            ),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadSavings,
              color: AppColors.primaryBrand,
              child: FadeTransition(
                opacity: _fadeAnim,
                child: ValueListenableBuilder<int>(
                  valueListenable: _filterIndex,
                  builder: (context, filterIndex, _) {
                    final filtered =
                        SavingHelper.filterByTab(_savings, filterIndex);

                    return CustomScrollView(
                      slivers: [
                        summarySliver,
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                            child: Row(
                              children: List.generate(_filterLabels.length, (i) {
                                final sel = filterIndex == i;
                                return GestureDetector(
                                  onTap: () => _filterIndex.value = i,
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 160),
                                    margin: const EdgeInsets.only(right: 10),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 18,
                                      vertical: 9,
                                    ),
                                    decoration: BoxDecoration(
                                      color: sel
                                          ? AppColors.primaryBrand
                                          : (isDark
                                              ? AppColors.surfaceDark
                                              : Colors.white),
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(
                                        color: sel
                                            ? AppColors.primaryBrand
                                            : (isDark
                                                ? AppColors.borderDark
                                                : AppColors.borderLight),
                                      ),
                                    ),
                                    child: Text(
                                      _filterLabels[i],
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: sel
                                            ? Colors.white
                                            : (isDark
                                                ? AppColors.textDarkSecondary
                                                : AppColors.textSecondary),
                                      ),
                                    ),
                                  ),
                                );
                              }),
                            ),
                          ),
                        ),
                        if (filtered.isEmpty)
                          SliverFillRemaining(
                            hasScrollBody: false,
                            child: _SavingsEmptyState(
                              hasAnySavings: _savings.isNotEmpty,
                              isDark: isDark,
                              onCreateTarget: _showAddSavingSheet,
                            ),
                          )
                        else
                          SliverPadding(
                            padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
                            sliver: SliverList(
                              delegate: SliverChildBuilderDelegate(
                                (ctx, i) {
                                  final item = filtered[i];
                                  return Padding(
                                    padding: const EdgeInsets.only(bottom: 14),
                                    child: SavingCard(
                                      saving: item,
                                      isDark: isDark,
                                      icon: SavingHelper.iconForSaving(item),
                                      daysLabel: SavingHelper.daysLabel(item),
                                      onDeposit: () => _showDepositSheet(item),
                                      onHistory: () => _showHistorySheet(item),
                                      onDelete: () => _confirmDelete(item),
                                    ),
                                  );
                                },
                                childCount: filtered.length,
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddSavingSheet,
        backgroundColor: AppColors.primaryBrand,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          'Target Baru',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        elevation: 2,
      ),
    );
  }
}

class _SavingsEmptyState extends StatelessWidget {
  final bool hasAnySavings;
  final bool isDark;
  final VoidCallback onCreateTarget;

  const _SavingsEmptyState({
    required this.hasAnySavings,
    required this.isDark,
    required this.onCreateTarget,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.savings_outlined,
            size: 64,
            color: AppColors.primaryBrand.withOpacity(0.45),
          ),
          const SizedBox(height: 16),
          Text(
            hasAnySavings ? 'Tidak ada data' : 'Belum ada target tabungan',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color:
                  isDark ? AppColors.textDarkPrimary : AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            hasAnySavings
                ? 'Coba pilih filter lain'
                : 'Yuk buat target pertamamu!',
            style: TextStyle(
              fontSize: 14,
              color: isDark
                  ? AppColors.textDarkSecondary
                  : AppColors.textSecondary,
            ),
          ),
          if (!hasAnySavings) ...[
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: onCreateTarget,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Buat Target'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryBrand,
                foregroundColor: Colors.white,
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
