import 'package:flutter/material.dart';

import '../../constants/app_colors.dart';
import '../../utils/report_calculator.dart';

class ReportMonthPickerSheet extends StatefulWidget {
  final DateTime initialSelectedMonth;

  const ReportMonthPickerSheet({
    super.key,
    required this.initialSelectedMonth,
  });

  @override
  State<ReportMonthPickerSheet> createState() => _ReportMonthPickerSheetState();
}

class _ReportMonthPickerSheetState extends State<ReportMonthPickerSheet> {
  late final ValueNotifier<int> _tempYear;

  @override
  void initState() {
    super.initState();
    _tempYear = ValueNotifier<int>(widget.initialSelectedMonth.year);
  }

  @override
  void dispose() {
    _tempYear.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        isDark ? AppColors.textDarkPrimary : AppColors.textPrimary;
    final unselectedBg =
        isDark ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9);
    final unselectedText =
        isDark ? AppColors.textDarkSecondary : const Color(0xFF475569);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF292F2B)
                    : const Color(0xFFCBD5E1),
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'Pilih Bulan Laporan',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: textColor,
              ),
            ),
            const SizedBox(height: 16),
            ValueListenableBuilder<int>(
              valueListenable: _tempYear,
              builder: (context, tempYear, _) {
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        IconButton(
                          onPressed: () => _tempYear.value = tempYear - 1,
                          icon: const Icon(Icons.chevron_left),
                        ),
                        Text(
                          '$tempYear',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: textColor,
                          ),
                        ),
                        IconButton(
                          onPressed: () => _tempYear.value = tempYear + 1,
                          icon: const Icon(Icons.chevron_right),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 4,
                        childAspectRatio: 2,
                        mainAxisSpacing: 8,
                        crossAxisSpacing: 8,
                      ),
                      itemCount: 12,
                      itemBuilder: (_, i) {
                        final month = i + 1;
                        final isSelected =
                            month == widget.initialSelectedMonth.month &&
                                tempYear == widget.initialSelectedMonth.year;

                        return GestureDetector(
                          onTap: () {
                            Navigator.pop(context, DateTime(tempYear, month));
                          },
                          child: Container(
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? const Color(0xFF5B4DFF)
                                  : unselectedBg,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              ReportCalculator.monthsShort[i],
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color:
                                    isSelected ? Colors.white : unselectedText,
                              ),
                            ),
                          ),
                        );
                      },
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
