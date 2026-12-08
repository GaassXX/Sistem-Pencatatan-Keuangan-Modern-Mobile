import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:syncfusion_flutter_xlsio/xlsio.dart' as xlsio;

import '../utils/category_helper.dart';

class ReportExportService {
  static const _monthNames = [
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

  static String _money(num value) {
    final isNegative = value < 0;
    final text = value.abs().round().toString();
    final formatted = text.replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => '.',
    );
    return isNegative ? '-Rp $formatted' : 'Rp $formatted';
  }

  static String _date(dynamic value) {
    final date = DateTime.tryParse(value?.toString() ?? '');
    if (date == null) return '-';
    return '${date.day.toString().padLeft(2, '0')} ${_monthNames[date.month - 1]} ${date.year}';
  }

  static String _description(dynamic tx) {
    final description = tx['description']?.toString().trim();
    return description == null || description.isEmpty ? '-' : description;
  }

  static String _sourceLabel(dynamic tx) {
    final wallet = tx['wallet'];
    if (wallet is Map && wallet['name'] != null) {
      final name = wallet['name'].toString().trim();
      if (name.isNotEmpty) return name;
    }
    final source = tx['source']?.toString().trim();
    return source == null || source.isEmpty ? '-' : source;
  }

  /// Memilih direktori penyimpanan laporan yang aman lintas versi Android:
  /// - Android (< 10 maupun >= 10): app-specific external storage (`/Android/data/<pkg>/files`)
  ///   yang tidak membutuhkan izin runtime storage dan kompatibel penuh dengan FileProvider (`open_filex`).
  /// - Fallback / platform lain: `getApplicationDocumentsDirectory()`.
  static Future<Directory> _resolveExportDirectory() async {
    if (Platform.isAndroid) {
      try {
        final extDir = await getExternalStorageDirectory();
        if (extDir != null) {
          return extDir;
        }
      } catch (_) {}
    }
    return getApplicationDocumentsDirectory();
  }

  static Future<File> createReport({
    required List<dynamic> transactions,
    required int year,
    int? month,
    required String format,
  }) async {
    final monthTransactions = transactions.where((tx) {
      final date = DateTime.tryParse(tx['date']?.toString() ?? '');
      return date != null &&
          date.year == year &&
          (month == null || date.month == month);
    }).toList()
      ..sort((a, b) =>
          (DateTime.tryParse(a['date']?.toString() ?? '') ?? DateTime(1900))
              .compareTo(DateTime.tryParse(b['date']?.toString() ?? '') ??
                  DateTime(1900)));

    double income = 0;
    double expense = 0;
    final categories = <String, double>{};
    for (final tx in monthTransactions) {
      final amount = amountValue(tx['amount']);
      final type = tx['type']?.toString().toLowerCase();
      if (type == 'income' || type == 'pemasukan') {
        income += amount;
      } else if (type == 'expense' || type == 'pengeluaran') {
        expense += amount;
        final category = categoryName(tx);
        categories[category] = (categories[category] ?? 0) + amount;
      }
    }
    final sortedCategories = categories.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final period =
        month == null ? 'Tahun $year' : '${_monthNames[month - 1]} $year';
    final directory = await _resolveExportDirectory();
    final safePeriod =
        month == null ? 'Tahun_$year' : '${_monthNames[month - 1]}_$year';

    if (format.toLowerCase() == 'excel' || format.toLowerCase() == 'xlsx') {
      return _createExcel(
        transactions: monthTransactions,
        categories: sortedCategories,
        income: income,
        expense: expense,
        period: period,
        file: File('${directory.path}/FinChat_Laporan_$safePeriod.xlsx'),
      );
    }
    return _createPdf(
      transactions: monthTransactions,
      categories: sortedCategories,
      income: income,
      expense: expense,
      period: period,
      file: File('${directory.path}/FinChat_Laporan_$safePeriod.pdf'),
    );
  }

  static Future<File> _createPdf({
    required List<dynamic> transactions,
    required List<MapEntry<String, double>> categories,
    required double income,
    required double expense,
    required String period,
    required File file,
  }) async {
    final pdf = pw.Document();
    final net = income - expense;
    final printedAt = _date(DateTime.now().toIso8601String());
    final insight = categories.isEmpty
        ? 'Belum ada pengeluaran pada periode ini.'
        : 'Pengeluaran terbesar: ${categories.first.key} (${_money(categories.first.value)}, ${expense == 0 ? 0 : (categories.first.value / expense * 100).round()}% dari total pengeluaran).';

    pdf.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(32),
      header: (_) => pw.Container(
        padding: const pw.EdgeInsets.only(bottom: 10),
        decoration: const pw.BoxDecoration(
          border: pw.Border(
            bottom: pw.BorderSide(color: PdfColors.indigo, width: 2),
          ),
        ),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          crossAxisAlignment: pw.CrossAxisAlignment.end,
          children: [
            pw.Text(
              'FinChat',
              style: pw.TextStyle(
                fontSize: 18,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.indigo,
              ),
            ),
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.Text(
                  'LAPORAN KEUANGAN',
                  style: pw.TextStyle(
                    fontSize: 10,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.grey800,
                  ),
                ),
                pw.SizedBox(height: 2),
                pw.Text(
                  period,
                  style: const pw.TextStyle(
                    fontSize: 9,
                    color: PdfColors.grey600,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      build: (_) => [
        pw.SizedBox(height: 12),
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              'Periode: $period',
              style: pw.TextStyle(
                fontSize: 11,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.grey800,
              ),
            ),
            pw.Text(
              'Dicetak: $printedAt • ${transactions.length} transaksi',
              style: const pw.TextStyle(
                fontSize: 9,
                color: PdfColors.grey600,
              ),
            ),
          ],
        ),
        pw.SizedBox(height: 14),
        pw.Table(
          border: pw.TableBorder.all(color: PdfColors.grey300),
          columnWidths: const {
            0: pw.FlexColumnWidth(1),
            1: pw.FlexColumnWidth(1),
            2: pw.FlexColumnWidth(1),
          },
          children: [
            pw.TableRow(
              decoration: const pw.BoxDecoration(color: PdfColors.grey100),
              children: [
                _pdfSummaryCell('PEMASUKAN', PdfColors.green800),
                _pdfSummaryCell('PENGELUARAN', PdfColors.red800),
                _pdfSummaryCell(
                  'SALDO BERSIH',
                  net >= 0 ? PdfColors.indigo : PdfColors.red800,
                ),
              ],
            ),
            pw.TableRow(
              children: [
                _pdfSummaryCell(_money(income), PdfColors.green800,
                    large: true),
                _pdfSummaryCell(_money(expense), PdfColors.red800, large: true),
                _pdfSummaryCell(
                  _money(net),
                  net >= 0 ? PdfColors.indigo : PdfColors.red800,
                  large: true,
                ),
              ],
            ),
          ],
        ),
        pw.SizedBox(height: 14),
        pw.Container(
          width: double.infinity,
          padding: const pw.EdgeInsets.all(12),
          decoration: const pw.BoxDecoration(
            color: PdfColors.indigo50,
            border: pw.Border(
              left: pw.BorderSide(color: PdfColors.indigo, width: 3),
            ),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                'INSIGHT KEUANGAN',
                style: pw.TextStyle(
                  fontSize: 9.5,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.indigo,
                ),
              ),
              pw.SizedBox(height: 5),
              pw.Text(insight, style: const pw.TextStyle(fontSize: 9.5)),
              if (income > 0)
                pw.Padding(
                  padding: const pw.EdgeInsets.only(top: 4),
                  child: pw.Text(
                    'Pengeluaran menggunakan ${(expense / income * 100).round()}% dari pemasukan.',
                    style: const pw.TextStyle(fontSize: 9.5),
                  ),
                ),
            ],
          ),
        ),
        pw.SizedBox(height: 18),
        pw.Text(
          'Pengeluaran per Kategori',
          style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
        ),
        pw.SizedBox(height: 8),
        if (categories.isEmpty)
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.grey300),
            ),
            child: pw.Text(
              'Belum ada pengeluaran pada periode ini.',
              style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600),
            ),
          )
        else
          pw.TableHelper.fromTextArray(
            headers: ['Kategori', 'Total Pengeluaran', 'Porsi'],
            data: categories.map((entry) {
              final pct =
                  expense == 0 ? 0 : (entry.value / expense * 100).round();
              return [entry.key, _money(entry.value), '$pct%'];
            }).toList(),
            headerStyle: pw.TextStyle(
              fontSize: 8.5,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.white,
            ),
            headerDecoration: const pw.BoxDecoration(color: PdfColors.indigo),
            oddRowDecoration: const pw.BoxDecoration(color: PdfColors.grey50),
            cellStyle: const pw.TextStyle(fontSize: 8.5),
            cellPadding:
                const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            border: const pw.TableBorder(
              horizontalInside: pw.BorderSide(color: PdfColors.grey300),
              bottom: pw.BorderSide(color: PdfColors.grey300),
              left: pw.BorderSide(color: PdfColors.grey300),
              right: pw.BorderSide(color: PdfColors.grey300),
            ),
            headerAlignments: const {
              0: pw.Alignment.centerLeft,
              1: pw.Alignment.centerRight,
              2: pw.Alignment.centerRight,
            },
            cellAlignments: const {
              0: pw.Alignment.centerLeft,
              1: pw.Alignment.centerRight,
              2: pw.Alignment.centerRight,
            },
            columnWidths: const {
              0: pw.FlexColumnWidth(2.6),
              1: pw.FlexColumnWidth(1.6),
              2: pw.FlexColumnWidth(0.9),
            },
          ),
        pw.SizedBox(height: 20),
        pw.Text(
          'Rincian Transaksi',
          style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
        ),
        pw.SizedBox(height: 8),
        if (transactions.isEmpty)
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.grey300),
            ),
            child: pw.Text(
              'Tidak ada transaksi pada periode ini.',
              style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600),
            ),
          )
        else
          pw.TableHelper.fromTextArray(
            headers: ['Tanggal', 'Deskripsi', 'Kategori', 'Jenis', 'Jumlah'],
            data: transactions
                .map((tx) => [
                      _date(tx['date']),
                      _description(tx),
                      categoryName(tx),
                      (tx['type']?.toString().toLowerCase() == 'income' ||
                              tx['type']?.toString().toLowerCase() ==
                                  'pemasukan')
                          ? 'Pemasukan'
                          : 'Pengeluaran',
                      _money(amountValue(tx['amount'])),
                    ])
                .toList(),
            headerStyle: pw.TextStyle(
              fontSize: 8.5,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.white,
            ),
            headerDecoration: const pw.BoxDecoration(color: PdfColors.indigo),
            oddRowDecoration: const pw.BoxDecoration(color: PdfColors.grey50),
            cellStyle: const pw.TextStyle(fontSize: 8),
            cellPadding:
                const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 6),
            border: const pw.TableBorder(
              horizontalInside: pw.BorderSide(color: PdfColors.grey300),
              bottom: pw.BorderSide(color: PdfColors.grey300),
              left: pw.BorderSide(color: PdfColors.grey300),
              right: pw.BorderSide(color: PdfColors.grey300),
            ),
            headerAlignments: const {
              0: pw.Alignment.centerLeft,
              1: pw.Alignment.centerLeft,
              2: pw.Alignment.centerLeft,
              3: pw.Alignment.centerLeft,
              4: pw.Alignment.centerRight,
            },
            cellAlignments: const {
              0: pw.Alignment.centerLeft,
              1: pw.Alignment.centerLeft,
              2: pw.Alignment.centerLeft,
              3: pw.Alignment.centerLeft,
              4: pw.Alignment.centerRight,
            },
            columnWidths: const {
              0: pw.FlexColumnWidth(1.4),
              1: pw.FlexColumnWidth(2.2),
              2: pw.FlexColumnWidth(1.4),
              3: pw.FlexColumnWidth(1.1),
              4: pw.FlexColumnWidth(1.5),
            },
          ),
      ],
      footer: (context) => pw.Container(
        margin: const pw.EdgeInsets.only(top: 10),
        padding: const pw.EdgeInsets.only(top: 6),
        decoration: const pw.BoxDecoration(
          border: pw.Border(
            top: pw.BorderSide(color: PdfColors.grey300, width: 0.5),
          ),
        ),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              'FinChat • Laporan Keuangan Otomatis',
              style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
            ),
            pw.Text(
              'Halaman ${context.pageNumber} dari ${context.pagesCount}',
              style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
            ),
          ],
        ),
      ),
    ));
    await file.writeAsBytes(await pdf.save());
    return file;
  }

  static pw.Widget _pdfSummaryCell(
    String text,
    PdfColor color, {
    bool large = false,
  }) =>
      pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: pw.Text(
          text,
          style: pw.TextStyle(
            fontSize: large ? 11.5 : 8,
            fontWeight: pw.FontWeight.bold,
            color: color,
          ),
        ),
      );

  static Future<File> _createExcel({
    required List<dynamic> transactions,
    required List<MapEntry<String, double>> categories,
    required double income,
    required double expense,
    required String period,
    required File file,
  }) async {
    final workbook = xlsio.Workbook(2);
    final summary = workbook.worksheets[0]..name = 'Ringkasan';
    final detail = workbook.worksheets[1]..name = 'Transaksi';

    // ── Sheet 1: Ringkasan ─────────────────────────────────────────
    summary.getRangeByName('A1:D1').merge();
    summary.getRangeByName('A1').setText('FINCHAT | LAPORAN KEUANGAN');
    summary.getRangeByName('A1:D1').rowHeight = 30;
    summary.getRangeByName('A1:D1').cellStyle
      ..bold = true
      ..fontSize = 15
      ..fontColor = '#FFFFFF'
      ..backColor = '#5B4DFF'
      ..hAlign = xlsio.HAlignType.left
      ..vAlign = xlsio.VAlignType.center;

    summary.getRangeByName('A2').setText('Periode');
    summary.getRangeByName('A2').cellStyle
      ..bold = true
      ..fontColor = '#334155';
    summary.getRangeByName('B2:D2').merge();
    summary.getRangeByName('B2').setText(period);
    summary.getRangeByName('A2:D2').rowHeight = 20;

    summary.getRangeByName('A4:D4').merge();
    summary.getRangeByName('A4').setText('Ringkasan Arus Kas');
    summary.getRangeByName('A4').cellStyle
      ..bold = true
      ..fontSize = 11
      ..fontColor = '#0F172A';

    final summaryRows = [
      ['Jenis', 'Jumlah'],
      ['Pemasukan', income],
      ['Pengeluaran', expense],
      ['Saldo Bersih', income - expense],
    ];
    for (var row = 0; row < summaryRows.length; row++) {
      final rowIdx = row + 5;
      summary.getRangeByIndex(rowIdx, 1).setValue(summaryRows[row][0]);
      summary.getRangeByIndex(rowIdx, 2).setValue(summaryRows[row][1]);
      summary.getRangeByIndex(rowIdx, 1, rowIdx, 2).rowHeight = 22;
    }
    summary.getRangeByName('A5:B5').cellStyle
      ..bold = true
      ..fontColor = '#FFFFFF'
      ..backColor = '#334155'
      ..vAlign = xlsio.VAlignType.center;
    summary.getRangeByName('B5').cellStyle.hAlign = xlsio.HAlignType.right;

    summary.getRangeByName('A5:B8').cellStyle.borders.all
      ..lineStyle = xlsio.LineStyle.thin
      ..color = '#CBD5E1';
    summary.getRangeByName('B6:B8')
      ..numberFormat = '"Rp" #,##0;-"Rp" #,##0;"Rp" 0'
      ..cellStyle.hAlign = xlsio.HAlignType.right;
    summary.getRangeByName('B6').cellStyle.fontColor = '#059669';
    summary.getRangeByName('B7').cellStyle.fontColor = '#DC2626';
    summary.getRangeByName('A8:B8').cellStyle
      ..bold = true
      ..backColor = '#EEF2FF';
    summary.getRangeByName('B8').cellStyle.fontColor =
        (income - expense) >= 0 ? '#4F46E5' : '#DC2626';

    summary.getRangeByName('A10:D10').merge();
    summary.getRangeByName('A10').setText('Pengeluaran per Kategori');
    summary.getRangeByName('A10').cellStyle
      ..bold = true
      ..fontSize = 11
      ..fontColor = '#0F172A';

    summary.getRangeByName('A11').setText('Kategori');
    summary.getRangeByName('B11').setText('Jumlah');
    summary.getRangeByName('C11').setText('Visual');
    summary.getRangeByName('D11').setText('Porsi');
    summary.getRangeByName('A11:D11').rowHeight = 22;
    summary.getRangeByName('A11:D11').cellStyle
      ..bold = true
      ..fontColor = '#FFFFFF'
      ..backColor = '#334155'
      ..vAlign = xlsio.VAlignType.center;
    summary.getRangeByName('B11').cellStyle.hAlign = xlsio.HAlignType.right;
    summary.getRangeByName('D11').cellStyle.hAlign = xlsio.HAlignType.right;

    if (categories.isEmpty) {
      summary.getRangeByName('A12:D12').merge();
      summary
          .getRangeByName('A12')
          .setText('Belum ada pengeluaran pada periode ini.');
      summary.getRangeByName('A12:D12').rowHeight = 22;
      summary.getRangeByName('A12:D12').cellStyle
        ..fontColor = '#64748B'
        ..vAlign = xlsio.VAlignType.center;
      summary.getRangeByName('A11:D12').cellStyle.borders.all
        ..lineStyle = xlsio.LineStyle.thin
        ..color = '#CBD5E1';
    } else {
      for (var index = 0; index < categories.length; index++) {
        final row = 12 + index;
        summary.getRangeByIndex(row, 1).setText(categories[index].key);
        summary.getRangeByIndex(row, 2).setNumber(categories[index].value);
        final share = expense == 0 ? 0.0 : categories[index].value / expense;
        summary
            .getRangeByIndex(row, 3)
            .setText('■' * (share * 20).round().clamp(1, 20));
        summary.getRangeByIndex(row, 4).setNumber(share);
        summary.getRangeByIndex(row, 1, row, 4).rowHeight = 20;
        if (index.isOdd) {
          summary.getRangeByIndex(row, 1, row, 4).cellStyle.backColor =
              '#F8FAFC';
        }
      }
      final lastCatRow = 11 + categories.length;
      summary.getRangeByIndex(12, 2, lastCatRow, 2)
        ..numberFormat = '"Rp" #,##0;-"Rp" #,##0;"Rp" 0'
        ..cellStyle.hAlign = xlsio.HAlignType.right;
      summary.getRangeByIndex(12, 4, lastCatRow, 4)
        ..numberFormat = '0%'
        ..cellStyle.hAlign = xlsio.HAlignType.right;
      summary.getRangeByIndex(12, 3, lastCatRow, 3).cellStyle.fontColor =
          '#5B4DFF';
      summary.getRangeByIndex(11, 1, lastCatRow, 4).cellStyle.borders.all
        ..lineStyle = xlsio.LineStyle.thin
        ..color = '#CBD5E1';
    }

    summary.getRangeByName('A:A').columnWidth = 24;
    summary.getRangeByName('B:B').columnWidth = 20;
    summary.getRangeByName('C:C').columnWidth = 24;
    summary.getRangeByName('D:D').columnWidth = 12;

    // ── Sheet 2: Rincian Transaksi ─────────────────────────────────
    detail.getRangeByName('A1:F1').merge();
    detail.getRangeByName('A1').setText('FINCHAT | RINCIAN TRANSAKSI ($period)');
    detail.getRangeByName('A1:F1').rowHeight = 30;
    detail.getRangeByName('A1:F1').cellStyle
      ..bold = true
      ..fontSize = 14
      ..fontColor = '#FFFFFF'
      ..backColor = '#5B4DFF'
      ..hAlign = xlsio.HAlignType.left
      ..vAlign = xlsio.VAlignType.center;

    final headers = [
      'Tanggal',
      'Deskripsi',
      'Kategori',
      'Jenis',
      'Jumlah',
      'Sumber',
    ];
    for (var column = 0; column < headers.length; column++) {
      detail.getRangeByIndex(2, column + 1).setText(headers[column]);
    }
    detail.getRangeByName('A2:F2').rowHeight = 22;
    detail.getRangeByName('A2:F2').cellStyle
      ..bold = true
      ..fontColor = '#FFFFFF'
      ..backColor = '#334155'
      ..vAlign = xlsio.VAlignType.center;
    detail.getRangeByName('E2').cellStyle.hAlign = xlsio.HAlignType.right;

    if (transactions.isEmpty) {
      detail.getRangeByName('A3:F3').merge();
      detail
          .getRangeByName('A3')
          .setText('Tidak ada transaksi pada periode ini.');
      detail.getRangeByName('A3:F3').rowHeight = 22;
      detail.getRangeByName('A3:F3').cellStyle
        ..fontColor = '#64748B'
        ..vAlign = xlsio.VAlignType.center;
      detail.getRangeByName('A2:F3').cellStyle.borders.all
        ..lineStyle = xlsio.LineStyle.thin
        ..color = '#CBD5E1';
    } else {
      for (var index = 0; index < transactions.length; index++) {
        final tx = transactions[index];
        final type = tx['type']?.toString().toLowerCase();
        final isIncome = type == 'income' || type == 'pemasukan';
        final row = index + 3;
        detail
            .getRangeByIndex(row, 1)
            .setValue(DateTime.tryParse(tx['date']?.toString() ?? '') ?? '');
        detail.getRangeByIndex(row, 2).setText(_description(tx));
        detail.getRangeByIndex(row, 3).setText(categoryName(tx));
        detail
            .getRangeByIndex(row, 4)
            .setText(isIncome ? 'Pemasukan' : 'Pengeluaran');
        detail.getRangeByIndex(row, 5).setNumber(amountValue(tx['amount']));
        detail.getRangeByIndex(row, 6).setText(_sourceLabel(tx));

        final rowRange = detail.getRangeByIndex(row, 1, row, 6);
        rowRange.rowHeight = 20;
        rowRange.cellStyle.vAlign = xlsio.VAlignType.center;
        if (index.isOdd) {
          rowRange.cellStyle.backColor = '#F8FAFC';
        }
        detail.getRangeByIndex(row, 5).cellStyle.fontColor =
            isIncome ? '#059669' : '#DC2626';
      }
      final lastTxRow = transactions.length + 2;
      detail.getRangeByIndex(3, 1, lastTxRow, 1).numberFormat = 'dd mmm yyyy';
      detail.getRangeByIndex(3, 5, lastTxRow, 5)
        ..numberFormat = '"Rp" #,##0;-"Rp" #,##0;"Rp" 0'
        ..cellStyle.hAlign = xlsio.HAlignType.right;
      detail.getRangeByIndex(2, 1, lastTxRow, 6).cellStyle.borders.all
        ..lineStyle = xlsio.LineStyle.thin
        ..color = '#CBD5E1';
    }

    detail.getRangeByName('A:A').columnWidth = 15;
    detail.getRangeByName('B:B').columnWidth = 30;
    detail.getRangeByName('C:C').columnWidth = 20;
    detail.getRangeByName('D:D').columnWidth = 15;
    detail.getRangeByName('E:E').columnWidth = 18;
    detail.getRangeByName('F:F').columnWidth = 18;

    final bytes = workbook.saveAsStream();
    workbook.dispose();
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }
}
