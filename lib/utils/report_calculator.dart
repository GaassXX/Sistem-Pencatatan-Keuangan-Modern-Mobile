import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import '../widgets/reports/donut_chart.dart';
import 'category_helper.dart';

enum ReportFilterType {
  thisMonth,
  lastMonth,
  quarter,
  year,
  customMonth,
}

class ReportPeriodSummary {
  final double income;
  final double expense;
  final double netBalance;
  final List<dynamic> expenseTransactions;

  const ReportPeriodSummary({
    required this.income,
    required this.expense,
    required this.netBalance,
    required this.expenseTransactions,
  });
}

class FinancialHealthResult {
  final String status;
  final Color color;
  final String advice;

  const FinancialHealthResult({
    required this.status,
    required this.color,
    required this.advice,
  });
}

class ReportCalculator {
  static const List<String> monthsFull = [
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

  static const List<String> monthsShort = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agt',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];

  static const List<Color> _donutPalette = [
    AppColors.brandBlue,
    AppColors.expense,
    AppColors.income,
    AppColors.warning,
    Color(0xFF8B5CF6), // Purple
    Color(0xFF06B6D4), // Cyan
    Color(0xFFEC4899), // Pink
    Color(0xFF64748B), // Slate
  ];

  static int getQuarter(int month) => ((month - 1) ~/ 3) + 1;

  static String getDateRangeLabel(
    DateTime selectedMonth,
    ReportFilterType filterType,
  ) {
    final y = selectedMonth.year;
    final m = selectedMonth.month;

    switch (filterType) {
      case ReportFilterType.thisMonth:
      case ReportFilterType.lastMonth:
      case ReportFilterType.customMonth:
        final lastDay = DateTime(y, m + 1, 0).day;
        final mShort = monthsShort[m - 1];
        return '01 $mShort $y - $lastDay $mShort $y';

      case ReportFilterType.quarter:
        final q = getQuarter(m);
        final startM = (q - 1) * 3 + 1;
        final endM = q * 3;
        final lastDay = DateTime(y, endM + 1, 0).day;
        return '01 ${monthsShort[startM - 1]} $y - $lastDay ${monthsShort[endM - 1]} $y';

      case ReportFilterType.year:
        return '01 Jan $y - 31 Des $y';
    }
  }

  static String getPeriodTitle(
    DateTime selectedMonth,
    ReportFilterType filterType,
  ) {
    final y = selectedMonth.year;
    final m = selectedMonth.month;

    switch (filterType) {
      case ReportFilterType.thisMonth:
        return 'Bulan Ini (${monthsShort[m - 1]} $y)';
      case ReportFilterType.lastMonth:
        return 'Bulan Lalu (${monthsShort[m - 1]} $y)';
      case ReportFilterType.customMonth:
        return '${monthsFull[m - 1]} $y';
      case ReportFilterType.quarter:
        return 'Q${getQuarter(m)} $y';
      case ReportFilterType.year:
        return 'Tahun $y';
    }
  }

  static String getPeriodShortBadge(
    DateTime selectedMonth,
    ReportFilterType filterType,
  ) {
    final y = selectedMonth.year;
    final m = selectedMonth.month;

    switch (filterType) {
      case ReportFilterType.thisMonth:
      case ReportFilterType.lastMonth:
      case ReportFilterType.customMonth:
        return '${monthsShort[m - 1]} $y';
      case ReportFilterType.quarter:
        return 'Q${getQuarter(m)} $y';
      case ReportFilterType.year:
        return 'Tahun $y';
    }
  }

  static List<dynamic> filterTransactionsByPeriod(
    List<dynamic> transactions,
    DateTime selectedMonth,
    ReportFilterType filterType,
  ) {
    final y = selectedMonth.year;
    final m = selectedMonth.month;

    return transactions.where((tx) {
      final dateStr = tx['date']?.toString();
      if (dateStr == null) return false;
      final txDate = DateTime.tryParse(dateStr);
      if (txDate == null) return false;

      switch (filterType) {
        case ReportFilterType.thisMonth:
        case ReportFilterType.lastMonth:
        case ReportFilterType.customMonth:
          return txDate.year == y && txDate.month == m;

        case ReportFilterType.quarter:
          final q = getQuarter(m);
          final startM = (q - 1) * 3 + 1;
          final endM = q * 3;
          return txDate.year == y &&
              txDate.month >= startM &&
              txDate.month <= endM;

        case ReportFilterType.year:
          return txDate.year == y;
      }
    }).toList();
  }

  static ReportPeriodSummary aggregatePeriod(List<dynamic> periodTransactions) {
    double periodIncome = 0.0;
    double periodExpense = 0.0;
    final List<dynamic> periodExpenseTxs = [];

    for (final tx in periodTransactions) {
      final type = tx['type']?.toString().toLowerCase();
      final rawAmount = tx['amount'] ?? 0;
      final amt = (rawAmount is num)
          ? rawAmount.toDouble()
          : (double.tryParse(rawAmount.toString()) ?? 0.0);

      if (type == 'income' || type == 'pemasukan') {
        periodIncome += amt;
      } else if (type == 'expense' || type == 'pengeluaran') {
        periodExpense += amt;
        periodExpenseTxs.add(tx);
      }
    }

    return ReportPeriodSummary(
      income: periodIncome,
      expense: periodExpense,
      netBalance: periodIncome - periodExpense,
      expenseTransactions: periodExpenseTxs,
    );
  }

  static List<CategoryDonutData> buildCategoryDonutItems(
    List<dynamic> filteredExpenses,
  ) {
    if (filteredExpenses.isEmpty) return const [];

    final Map<String, double> categorySums = {};
    for (final tx in filteredExpenses) {
      final cat = categoryName(tx);
      final rawAmount = tx['amount'] ?? 0;
      final amount = (rawAmount is num)
          ? rawAmount.toDouble()
          : (double.tryParse(rawAmount.toString()) ?? 0.0);
      categorySums[cat] = (categorySums[cat] ?? 0.0) + amount;
    }

    final sortedEntries = categorySums.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return List.generate(sortedEntries.length, (i) {
      final entry = sortedEntries[i];
      return CategoryDonutData(
        name: entry.key,
        amount: entry.value,
        color: _donutPalette[i % _donutPalette.length],
        icon: categoryIcon(entry.key),
      );
    });
  }

  static FinancialHealthResult evaluateFinancialHealth(
    double income,
    double expense,
  ) {
    final double ratio =
        income > 0 ? (expense / income) * 100 : (expense > 0 ? 100.0 : 0.0);

    if (income == 0 && expense == 0) {
      return const FinancialHealthResult(
        status: 'Netral',
        color: AppColors.brandBlue,
        advice: 'Belum ada transaksi pada periode yang dipilih.',
      );
    }
    if (ratio <= 50) {
      return const FinancialHealthResult(
        status: 'Sangat Sehat',
        color: Color(0xFF059669),
        advice:
            'Pengeluaran Anda terkontrol dengan baik di bawah 50% dari pemasukan!',
      );
    }
    if (ratio <= 80) {
      return const FinancialHealthResult(
        status: 'Cukup Baik',
        color: Color(0xFFF59E0B),
        advice:
            'Pengeluaran mendekati batas ideal. Tetap jaga alokasi tabungan Anda.',
      );
    }
    return const FinancialHealthResult(
      status: 'Perlu Waspada',
      color: Color(0xFFEF4444),
      advice:
          'Pengeluaran melampaui 80% pemasukan. Evaluasi pengeluaran non-primer.',
    );
  }
}
