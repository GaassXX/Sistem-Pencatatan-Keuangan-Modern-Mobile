import 'dart:math';
import 'package:flutter/material.dart';

import '../../constants/app_colors.dart';
import '../../utils/category_helper.dart';

// ── Interactive Cash Flow Comparison Chart ──────────────────────────

class InteractiveCashFlowComparisonChart extends StatefulWidget {
  final List<dynamic> monthlyData;
  final bool isDark;

  const InteractiveCashFlowComparisonChart({
    super.key,
    required this.monthlyData,
    required this.isDark,
  });

  @override
  State<InteractiveCashFlowComparisonChart> createState() =>
      _InteractiveCashFlowComparisonChartState();
}

class _InteractiveCashFlowComparisonChartState
    extends State<InteractiveCashFlowComparisonChart> {
  int? _selectedIndex;
  bool _showIncome = true;
  bool _showExpense = true;

  @override
  void initState() {
    super.initState();
    if (widget.monthlyData.isNotEmpty) {
      // Default pilih bulan terakhir (data paling baru)
      _selectedIndex = widget.monthlyData.length - 1;
    }
  }

  @override
  void didUpdateWidget(covariant InteractiveCashFlowComparisonChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.monthlyData.isNotEmpty) {
      if (_selectedIndex == null || _selectedIndex! >= widget.monthlyData.length) {
        _selectedIndex = widget.monthlyData.length - 1;
      }
    } else {
      _selectedIndex = null;
    }
  }

  void _onMonthTap(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  void _toggleFilter({required bool isIncome}) {
    setState(() {
      if (isIncome) {
        // Jangan biarkan keduanya mati sekaligus
        if (_showIncome && !_showExpense) {
          _showExpense = true;
        } else {
          _showIncome = !_showIncome;
        }
      } else {
        if (_showExpense && !_showIncome) {
          _showIncome = true;
        } else {
          _showExpense = !_showExpense;
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDark;
    final monthlyData = widget.monthlyData;
    final cardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final borderColor = isDark ? const Color(0xFF334155) : const Color(0xFFF1F5F9);
    final textColor = isDark ? AppColors.textDarkPrimary : AppColors.textPrimary;
    final secondaryText = isDark ? AppColors.textDarkSecondary : AppColors.textSecondary;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.2 : 0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Bar
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFF06B6D4).withOpacity(0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.bar_chart_rounded,
                        color: Color(0xFF06B6D4),
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Perbandingan Arus Kas',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: textColor,
                            ),
                          ),
                          Text(
                            'Tren pemasukan & pengeluaran historis',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              color: secondaryText,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              // Tip / Indicator interaktif
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF334155) : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.touch_app_outlined, size: 12, color: secondaryText),
                    const SizedBox(width: 3),
                    Text(
                      'Ketuk bar',
                      style: TextStyle(
                        fontSize: 10,
                        color: secondaryText,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          if (monthlyData.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(child: Text('Belum ada data grafik perbandingan')),
            )
          else ...[
            // ── Inline Dynamic Detail Card (Ketika bar diklik) ───
            if (_selectedIndex != null && _selectedIndex! < monthlyData.length)
              _buildSelectedMonthDetail(monthlyData[_selectedIndex!], isDark),

            const SizedBox(height: 12),

            // ── Interactive Legend Buttons (Bisa diklik hijau & merah) ───
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                _buildClickableLegend(
                  color: const Color(0xFF059669),
                  label: 'Pemasukan',
                  isActive: _showIncome,
                  onTap: () => _toggleFilter(isIncome: true),
                  isDark: isDark,
                ),
                const SizedBox(width: 12),
                _buildClickableLegend(
                  color: const Color(0xFFEF4444),
                  label: 'Pengeluaran',
                  isActive: _showExpense,
                  onTap: () => _toggleFilter(isIncome: false),
                  isDark: isDark,
                ),
              ],
            ),

            const SizedBox(height: 14),

            // ── Interactive Bar Chart ───
            SizedBox(
              height: 148,
              child: _buildInteractiveBars(monthlyData, isDark),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSelectedMonthDetail(dynamic item, bool isDark) {
    final month = item['month']?.toString() ?? '-';
    final inc = (item['income'] ?? 0).toDouble();
    final exp = (item['expense'] ?? 0).toDouble();
    final net = (item['net'] ?? (inc - exp)).toDouble();
    final isSurplus = net >= 0;

    final detailBg = isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
    final borderColor = isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
    final textColor = isDark ? AppColors.textDarkPrimary : AppColors.textPrimary;
    final secondaryText = isDark ? AppColors.textDarkSecondary : AppColors.textSecondary;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: detailBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(Icons.calendar_today_rounded, size: 12, color: Color(0xFF5B4DFF)),
                  const SizedBox(width: 5),
                  Text(
                    'Bulan: $month',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: textColor,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: isSurplus
                      ? const Color(0xFF059669).withOpacity(0.12)
                      : const Color(0xFFEF4444).withOpacity(0.12),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  isSurplus ? 'Surplus' : 'Defisit',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: isSurplus ? const Color(0xFF059669) : const Color(0xFFEF4444),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              // Pemasukan
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: const BoxDecoration(
                            color: Color(0xFF059669),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Pemasukan',
                          style: TextStyle(fontSize: 10, color: secondaryText),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      formatRupiahTx(inc),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF059669),
                      ),
                    ),
                  ],
                ),
              ),
              // Pengeluaran
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: const BoxDecoration(
                            color: Color(0xFFEF4444),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Pengeluaran',
                          style: TextStyle(fontSize: 10, color: secondaryText),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      formatRupiahTx(exp),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFFEF4444),
                      ),
                    ),
                  ],
                ),
              ),
              // Arus Bersih (Net)
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      'Arus Bersih',
                      style: TextStyle(fontSize: 10, color: secondaryText),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      (net >= 0 ? '+' : '') + formatRupiahTx(net),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: isSurplus ? const Color(0xFF059669) : const Color(0xFFEF4444),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildClickableLegend({
    required Color color,
    required String label,
    required bool isActive,
    required VoidCallback onTap,
    required bool isDark,
  }) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 200),
        opacity: isActive ? 1.0 : 0.4,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: isActive
                ? color.withOpacity(0.1)
                : (isDark ? const Color(0xFF334155).withOpacity(0.5) : const Color(0xFFE2E8F0)),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isActive ? color.withOpacity(0.4) : Colors.transparent,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                  color: isDark ? AppColors.textDarkPrimary : AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInteractiveBars(List<dynamic> monthlyData, bool isDark) {
    double maxVal = 1;
    for (final item in monthlyData) {
      final inc = (item['income'] ?? 0).toDouble();
      final exp = (item['expense'] ?? 0).toDouble();
      maxVal = max(maxVal, max(inc, exp));
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: monthlyData.asMap().entries.map((entry) {
        final index = entry.key;
        final item = entry.value;

        final month = item['month']?.toString() ?? '';
        final inc = (item['income'] ?? 0).toDouble();
        final exp = (item['expense'] ?? 0).toDouble();

        final incHeight = (inc / maxVal) * 96;
        final expHeight = (exp / maxVal) * 96;

        final isSelected = index == _selectedIndex;
        final hasSelection = _selectedIndex != null;
        final double opacity = (hasSelection && !isSelected) ? 0.35 : 1.0;

        return Expanded(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _onMonthTap(index),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                // Highlight indicator marker di atas bar
                AnimatedOpacity(
                  duration: const Duration(milliseconds: 200),
                  opacity: isSelected ? 1.0 : 0.0,
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 4),
                    width: 5,
                    height: 5,
                    decoration: const BoxDecoration(
                      color: Color(0xFF5B4DFF),
                      shape: BoxShape.circle,
                    ),
                  ),
                ),

                // Bar Group
                AnimatedOpacity(
                  duration: const Duration(milliseconds: 200),
                  opacity: opacity,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      // Bar Hijau (Pemasukan)
                      if (_showIncome)
                        GestureDetector(
                          onTap: () => _onMonthTap(index),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 250),
                            curve: Curves.easeOut,
                            width: isSelected ? 9.5 : 7.0,
                            height: max(4.0, incHeight),
                            decoration: BoxDecoration(
                              color: const Color(0xFF059669),
                              borderRadius: BorderRadius.circular(4),
                              boxShadow: isSelected
                                  ? [
                                      BoxShadow(
                                        color: const Color(0xFF059669).withOpacity(0.5),
                                        blurRadius: 6,
                                        offset: const Offset(0, 1),
                                      ),
                                    ]
                                  : null,
                            ),
                          ),
                        ),

                      if (_showIncome && _showExpense)
                        SizedBox(width: isSelected ? 4 : 3),

                      // Bar Merah (Pengeluaran)
                      if (_showExpense)
                        GestureDetector(
                          onTap: () => _onMonthTap(index),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 250),
                            curve: Curves.easeOut,
                            width: isSelected ? 9.5 : 7.0,
                            height: max(4.0, expHeight),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEF4444),
                              borderRadius: BorderRadius.circular(4),
                              boxShadow: isSelected
                                  ? [
                                      BoxShadow(
                                        color: const Color(0xFFEF4444).withOpacity(0.5),
                                        blurRadius: 6,
                                        offset: const Offset(0, 1),
                                      ),
                                    ]
                                  : null,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),

                const SizedBox(height: 8),

                // Label Bulan
                AnimatedDefaultTextStyle(
                  duration: const Duration(milliseconds: 200),
                  style: TextStyle(
                    fontSize: isSelected ? 11 : 10,
                    fontWeight: isSelected ? FontWeight.w800 : FontWeight.w500,
                    color: isSelected
                        ? const Color(0xFF5B4DFF)
                        : (isDark ? AppColors.textDarkSecondary : AppColors.textSecondary),
                  ),
                  child: Text(
                    month.length > 3 ? month.substring(0, 3) : month,
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }
}
