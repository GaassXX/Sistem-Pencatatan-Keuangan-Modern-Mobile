import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';

import '../../constants/app_colors.dart';
import '../../services/api_service.dart';
import '../../services/report_export_service.dart';
import '../../utils/report_calculator.dart';

class ExportReportModal extends StatefulWidget {
  final DateTime selectedMonth;

  const ExportReportModal({
    super.key,
    required this.selectedMonth,
  });

  @override
  State<ExportReportModal> createState() => _ExportReportModalState();
}

class _ExportReportModalState extends State<ExportReportModal> {
  final ValueNotifier<bool> _isFullYear = ValueNotifier<bool>(false);
  final ValueNotifier<String> _selectedFormat = ValueNotifier<String>('pdf');
  final ValueNotifier<bool> _isDownloading = ValueNotifier<bool>(false);
  final ValueNotifier<String?> _errorMessage = ValueNotifier<String?>(null);

  String get _currentMonthName =>
      ReportCalculator.monthsFull[widget.selectedMonth.month - 1];
  int get _year => widget.selectedMonth.year;

  @override
  void dispose() {
    _isFullYear.dispose();
    _selectedFormat.dispose();
    _isDownloading.dispose();
    _errorMessage.dispose();
    super.dispose();
  }

  Future<void> _handleDownload() async {
    _isDownloading.value = true;
    _errorMessage.value = null;

    try {
      final transactions = await ApiService.getTransactions();
      final file = await ReportExportService.createReport(
        transactions: transactions,
        year: _year,
        month: _isFullYear.value ? null : widget.selectedMonth.month,
        format: _selectedFormat.value,
      );

      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.pop(context);

      final result = await OpenFilex.open(file.path);
      final String message;
      final Color backgroundColor;
      switch (result.type) {
        case ResultType.done:
          message = 'Laporan berhasil diunduh dan dibuka';
          backgroundColor = const Color(0xFF059669);
          break;
        case ResultType.noAppToOpen:
          message =
              'Laporan berhasil disimpan di HP. Pasang aplikasi pembaca PDF/Excel untuk membukanya';
          backgroundColor = const Color(0xFF2563EB);
          break;
        default:
          message = 'Laporan tersimpan di: ${file.path}';
          backgroundColor = const Color(0xFFB45309);
      }
      messenger.showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: backgroundColor,
          duration: const Duration(seconds: 6),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      _isDownloading.value = false;
      _errorMessage.value = e.toString().replaceAll('Exception:', '').trim();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final textColor =
        isDark ? AppColors.textDarkPrimary : AppColors.textPrimary;
    final secondaryText =
        isDark ? AppColors.textDarkSecondary : AppColors.textSecondary;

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
                Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: const Color(0xFF5B4DFF).withOpacity(0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.file_download_outlined,
                        size: 20,
                        color: Color(0xFF5B4DFF),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Unduh Laporan Keuangan',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: textColor,
                          ),
                        ),
                        Text(
                          'Pilih cakupan periode & format berkas',
                          style:
                              TextStyle(fontSize: 11.5, color: secondaryText),
                        ),
                      ],
                    ),
                  ],
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close, size: 20),
                ),
              ],
            ),
            const SizedBox(height: 18),
            ValueListenableBuilder<String?>(
              valueListenable: _errorMessage,
              builder: (_, errorMessage, __) {
                if (errorMessage == null) return const SizedBox.shrink();
                return Container(
                  margin: const EdgeInsets.only(bottom: 14),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.red.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.error_outline,
                        color: Colors.red,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          errorMessage,
                          style: const TextStyle(
                            color: Colors.red,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
            Text(
              'Cakupan Periode Laporan',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: textColor,
              ),
            ),
            const SizedBox(height: 8),
            ValueListenableBuilder<bool>(
              valueListenable: _isFullYear,
              builder: (_, isFullYear, __) {
                return Row(
                  children: [
                    Expanded(
                      child: _ExportPeriodOption(
                        title: 'Bulan Ini',
                        subtitle: '$_currentMonthName $_year',
                        isSelected: !isFullYear,
                        icon: Icons.calendar_month_outlined,
                        onTap: () => _isFullYear.value = false,
                        isDark: isDark,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _ExportPeriodOption(
                        title: '1 Tahun Penuh',
                        subtitle: 'Tahun $_year (Jan - Des)',
                        isSelected: isFullYear,
                        icon: Icons.date_range_outlined,
                        onTap: () => _isFullYear.value = true,
                        isDark: isDark,
                      ),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 18),
            Text(
              'Format Unduhan',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: textColor,
              ),
            ),
            const SizedBox(height: 8),
            ValueListenableBuilder<String>(
              valueListenable: _selectedFormat,
              builder: (_, selectedFormat, __) {
                return Row(
                  children: [
                    Expanded(
                      child: _ExportFormatOption(
                        label: 'Dokumen PDF (.pdf)',
                        description: 'Ringkasan visual siap cetak/arsip',
                        icon: Icons.picture_as_pdf_outlined,
                        iconColor: const Color(0xFFEF4444),
                        isSelected: selectedFormat == 'pdf',
                        onTap: () => _selectedFormat.value = 'pdf',
                        isDark: isDark,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _ExportFormatOption(
                        label: 'Excel (.xlsx)',
                        description: 'Tabel spreadsheet terstruktur',
                        icon: Icons.table_chart_outlined,
                        iconColor: const Color(0xFF10B981),
                        isSelected: selectedFormat == 'excel',
                        onTap: () => _selectedFormat.value = 'excel',
                        isDark: isDark,
                      ),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color:
                    isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isDark
                      ? const Color(0xFF334155)
                      : const Color(0xFFE2E8F0),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.info_outline,
                    size: 16,
                    color: Color(0xFF5B4DFF),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Laporan mencakup ringkasan mutasi arus kas, perbandingan kategori pengeluaran, serta rincian seluruh daftar transaksi akun Anda.',
                      style: TextStyle(
                        fontSize: 11,
                        color: secondaryText,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            ListenableBuilder(
              listenable: Listenable.merge([
                _isDownloading,
                _isFullYear,
                _selectedFormat,
              ]),
              builder: (_, __) {
                final isDownloading = _isDownloading.value;
                final isFullYear = _isFullYear.value;
                final formatUpper = _selectedFormat.value.toUpperCase();

                return SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton.icon(
                    onPressed: isDownloading ? null : _handleDownload,
                    icon: isDownloading
                        ? const SizedBox.shrink()
                        : const Icon(Icons.download_rounded, size: 18),
                    label: isDownloading
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          )
                        : Text(
                            isFullYear
                                ? 'Unduh Laporan Tahun $_year ($formatUpper)'
                                : 'Unduh Laporan $_currentMonthName ($formatUpper)',
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF5B4DFF),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _ExportPeriodOption extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool isSelected;
  final IconData icon;
  final VoidCallback onTap;
  final bool isDark;

  const _ExportPeriodOption({
    required this.title,
    required this.subtitle,
    required this.isSelected,
    required this.icon,
    required this.onTap,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: isSelected
              ? const Color(0xFF5B4DFF).withOpacity(isDark ? 0.25 : 0.08)
              : (isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC)),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected
                ? const Color(0xFF5B4DFF)
                : (isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Icon(
                  icon,
                  size: 18,
                  color: isSelected
                      ? const Color(0xFF5B4DFF)
                      : (isDark ? Colors.white60 : Colors.grey),
                ),
                if (isSelected)
                  const Icon(
                    Icons.check_circle,
                    size: 16,
                    color: Color(0xFF5B4DFF),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              title,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: isSelected
                    ? const Color(0xFF5B4DFF)
                    : (isDark
                        ? AppColors.textDarkPrimary
                        : AppColors.textPrimary),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.5,
                color: isDark
                    ? AppColors.textDarkSecondary
                    : AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ExportFormatOption extends StatelessWidget {
  final String label;
  final String description;
  final IconData icon;
  final Color iconColor;
  final bool isSelected;
  final VoidCallback onTap;
  final bool isDark;

  const _ExportFormatOption({
    required this.label,
    required this.description,
    required this.icon,
    required this.iconColor,
    required this.isSelected,
    required this.onTap,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: isSelected
              ? const Color(0xFF5B4DFF).withOpacity(isDark ? 0.25 : 0.08)
              : (isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC)),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected
                ? const Color(0xFF5B4DFF)
                : (isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Icon(icon, size: 20, color: iconColor),
                if (isSelected)
                  const Icon(
                    Icons.check_circle,
                    size: 16,
                    color: Color(0xFF5B4DFF),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: isSelected
                    ? const Color(0xFF5B4DFF)
                    : (isDark
                        ? AppColors.textDarkPrimary
                        : AppColors.textPrimary),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              description,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10,
                color: isDark
                    ? AppColors.textDarkSecondary
                    : AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
