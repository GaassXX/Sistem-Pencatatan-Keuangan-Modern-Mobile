import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import '../services/api_service.dart';
import '../utils/report_calculator.dart';
import '../widgets/common/offline_banner.dart';
import '../widgets/reports/cash_flow_comparison_chart.dart';
import '../widgets/reports/cash_flow_summary_card.dart';
import '../widgets/reports/category_donut_card.dart';
import '../widgets/reports/export_report_modal.dart';
import '../widgets/reports/financial_health_card.dart';
import '../widgets/reports/overall_budget_card.dart';
import '../widgets/reports/report_month_picker_sheet.dart';
import '../widgets/reports/report_period_filter.dart';
import 'budget_page.dart';

export '../utils/report_calculator.dart' show ReportFilterType;

class _ReportPeriodSelection {
  final DateTime selectedMonth;
  final ReportFilterType filterType;

  const _ReportPeriodSelection({
    required this.selectedMonth,
    required this.filterType,
  });
}

class ReportsPage extends StatefulWidget {
  const ReportsPage({super.key});

  @override
  State<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends State<ReportsPage> {
  final ValueNotifier<_ReportPeriodSelection> _periodNotifier =
      ValueNotifier<_ReportPeriodSelection>(
    _ReportPeriodSelection(
      selectedMonth: DateTime.now(),
      filterType: ReportFilterType.thisMonth,
    ),
  );

  bool _isLoading = true;
  bool _isOffline = false;
  String? _errorMessage;

  List<dynamic> _transactions = [];
  List<dynamic> _dashboardChart = [];
  Map<String, dynamic> _budgetSummary = {};

  @override
  void initState() {
    super.initState();
    _loadReportData();
  }

  @override
  void dispose() {
    _periodNotifier.dispose();
    super.dispose();
  }

  Future<void> _loadReportData() async {
    setState(() {
      _isLoading = true;
      _isOffline = false;
      _errorMessage = null;
    });

    try {
      final results = await Future.wait([
        ApiService.getTransactions(),
        ApiService.getDashboardChart(),
        ApiService.getBudgets(),
      ]);

      final txList = results[0] as List<dynamic>;
      final chartResp = results[1] as Map<String, dynamic>;
      final budgetResp = results[2] as Map<String, dynamic>;
      final rawChart = chartResp['data'];
      final rawSummary = budgetResp['summary'];

      if (!mounted) return;
      setState(() {
        _transactions = txList;
        _budgetSummary = (rawSummary is Map<String, dynamic>) ? rawSummary : {};
        if (rawChart is List<dynamic>) {
          _dashboardChart = rawChart;
        } else if (rawChart is Map<String, dynamic> &&
            rawChart['monthly_data'] is List<dynamic>) {
          _dashboardChart = rawChart['monthly_data'] as List<dynamic>;
        } else {
          _dashboardChart = [];
        }
        _isOffline = false;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      if (OfflineBanner.isNetworkError(e)) {
        setState(() {
          _isOffline = true;
          _errorMessage = null;
          _isLoading = false;
        });
      } else {
        setState(() {
          _errorMessage = e.toString().replaceFirst('Exception: ', '');
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _showMonthPicker() async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final picked = await showModalBottomSheet<DateTime>(
      context: context,
      backgroundColor: isDark ? AppColors.surfaceDark : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => ReportMonthPickerSheet(
        initialSelectedMonth: _periodNotifier.value.selectedMonth,
      ),
    );

    if (picked == null || !mounted) return;
    final now = DateTime.now();
    final ReportFilterType nextFilter;
    if (picked.year == now.year && picked.month == now.month) {
      nextFilter = ReportFilterType.thisMonth;
    } else if (picked.year == now.year && picked.month == now.month - 1) {
      nextFilter = ReportFilterType.lastMonth;
    } else {
      nextFilter = ReportFilterType.customMonth;
    }

    _periodNotifier.value = _ReportPeriodSelection(
      selectedMonth: picked,
      filterType: nextFilter,
    );
  }

  void _openExportModal() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ExportReportModal(
        selectedMonth: _periodNotifier.value.selectedMonth,
      ),
    );
  }

  Future<void> _openBudgetPage() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const BudgetPage()),
    );
    if (mounted) {
      _loadReportData();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        isDark ? AppColors.textDarkPrimary : AppColors.textPrimary;
    final secondaryText =
        isDark ? AppColors.textDarkSecondary : AppColors.textSecondary;

    if (_isLoading) {
      return Scaffold(
        backgroundColor: isDark ? AppColors.bgDark : AppColors.bgLight,
        body: const Center(
          child: CircularProgressIndicator(color: Color(0xFF5B4DFF)),
        ),
      );
    }

    if (_errorMessage != null) {
      return Scaffold(
        backgroundColor: isDark ? AppColors.bgDark : AppColors.bgLight,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.error_outline_rounded,
                  size: 48,
                  color: AppColors.expense,
                ),
                const SizedBox(height: 12),
                Text(_errorMessage!, textAlign: TextAlign.center),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: _loadReportData,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Coba Lagi'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    // Kartu statis lintas filter periode agar tidak di-rebuild saat ganti chip periode.
    final overallBudgetSection = OverallBudgetCard(
      isDark: isDark,
      budgetSummary: _budgetSummary,
      onManageBudget: _openBudgetPage,
    );

    final comparisonChartSection = RepaintBoundary(
      child: InteractiveCashFlowComparisonChart(
        monthlyData: _dashboardChart,
        isDark: isDark,
      ),
    );

    return Scaffold(
      backgroundColor: isDark ? AppColors.bgDark : const Color(0xFFF8FAFC),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _loadReportData,
          color: const Color(0xFF5B4DFF),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 100),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_isOffline) ...[
                  OfflineBanner(onRetry: _loadReportData),
                  const SizedBox(height: 12),
                ],
                _ReportsHeader(
                  textColor: textColor,
                  secondaryText: secondaryText,
                  onExportTap: _openExportModal,
                ),
                const SizedBox(height: 14),
                ValueListenableBuilder<_ReportPeriodSelection>(
                  valueListenable: _periodNotifier,
                  builder: (context, period, _) {
                    final periodTxs =
                        ReportCalculator.filterTransactionsByPeriod(
                      _transactions,
                      period.selectedMonth,
                      period.filterType,
                    );
                    final summary =
                        ReportCalculator.aggregatePeriod(periodTxs);
                    final donutItems =
                        ReportCalculator.buildCategoryDonutItems(
                      summary.expenseTransactions,
                    );

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ReportPeriodFilter(
                          dateRangeLabel: ReportCalculator.getDateRangeLabel(
                            period.selectedMonth,
                            period.filterType,
                          ),
                          filterType: period.filterType,
                          isDark: isDark,
                          onOpenMonthPicker: _showMonthPicker,
                          onSelectFilter: (month, filter) {
                            _periodNotifier.value = _ReportPeriodSelection(
                              selectedMonth: month,
                              filterType: filter,
                            );
                          },
                        ),
                        const SizedBox(height: 18),
                        CashFlowSummaryCard(
                          isDark: isDark,
                          net: summary.netBalance,
                          income: summary.income,
                          expense: summary.expense,
                          periodTitle: ReportCalculator.getPeriodTitle(
                            period.selectedMonth,
                            period.filterType,
                          ),
                        ),
                        const SizedBox(height: 16),
                        overallBudgetSection,
                        const SizedBox(height: 16),
                        CategoryDonutCard(
                          isDark: isDark,
                          donutItems: donutItems,
                          totalPeriodExpense: summary.expense,
                          badgeLabel: ReportCalculator.getPeriodShortBadge(
                            period.selectedMonth,
                            period.filterType,
                          ),
                        ),
                        const SizedBox(height: 16),
                        comparisonChartSection,
                        const SizedBox(height: 16),
                        FinancialHealthCard(
                          isDark: isDark,
                          income: summary.income,
                          expense: summary.expense,
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ReportsHeader extends StatelessWidget {
  final Color textColor;
  final Color secondaryText;
  final VoidCallback onExportTap;

  const _ReportsHeader({
    required this.textColor,
    required this.secondaryText,
    required this.onExportTap,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: const Color(0xFF5B4DFF).withOpacity(0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.bar_chart_rounded,
                size: 22,
                color: Color(0xFF5B4DFF),
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Laporan Keuangan',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: textColor,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Ikhtisar performa & akun personal',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: secondaryText,
                  ),
                ),
              ],
            ),
          ],
        ),
        GestureDetector(
          onTap: onExportTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: const Color(0xFF5B4DFF),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.download_rounded, size: 15, color: Colors.white),
                SizedBox(width: 4),
                Text(
                  'Unduh',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
