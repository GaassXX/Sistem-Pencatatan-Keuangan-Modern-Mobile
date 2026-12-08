class ChatNominalParser {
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

  static final RegExp _qtyRegex = RegExp(
    r'(\d+)\s*(gelas|porsi|bungkus|buah|pcs|item|biji|cup|mangkok|piring|botol|kaleng|kotak|lembar|tiket|buku|pasang|orang|pack|pax|paket)',
    caseSensitive: false,
  );

  static final RegExp _nominalRegex = RegExp(
    r'(\d+(?:[\.,]\d+)?)\s*(rb|k|ribu|jt|juta|000)',
    caseSensitive: false,
  );

  static String formatDateHeader(DateTime date) {
    return 'Hari ini, ${date.day} ${_monthNames[date.month]} ${date.year}';
  }

  static String formatTime(DateTime dt) {
    final hour = dt.hour.toString().padLeft(2, '0');
    final minute = dt.minute.toString().padLeft(2, '0');
    return '$hour:$minute WIB';
  }

  /// Deteksi cerdas multi-nominal (misal: "Kopi 2 gelas 50rb").
  static Map<String, dynamic>? checkMultiNominal(String input) {
    final text = input.toLowerCase().trim();
    final qtyMatch = _qtyRegex.firstMatch(text);
    final nominalMatch = _nominalRegex.firstMatch(text);

    if (qtyMatch == null || nominalMatch == null) return null;

    final qtyStr = qtyMatch.group(1)!;
    final unitStr = qtyMatch.group(2)!;
    final qty = int.tryParse(qtyStr) ?? 2;

    final nomNumStr =
        nominalMatch.group(1)!.replaceAll('.', '').replaceAll(',', '');
    final nomUnit = nominalMatch.group(2)!.toLowerCase();
    double recAmount = double.tryParse(nomNumStr) ?? 0;
    if (nomUnit == 'rb' ||
        nomUnit == 'k' ||
        nomUnit == 'ribu' ||
        nomUnit == '000') {
      if (!nomNumStr.endsWith('000')) {
        recAmount *= 1000;
      }
    } else if (nomUnit == 'jt' || nomUnit == 'juta') {
      recAmount *= 1000000;
    }

    if (recAmount <= qty || recAmount < 1000) return null;

    String catGuess = 'Minuman / Kafe';
    if (text.contains('makan') ||
        text.contains('nasi') ||
        text.contains('ayam') ||
        text.contains('bakso')) {
      catGuess = 'Makanan & Minuman';
    } else if (text.contains('baju') ||
        text.contains('kaos') ||
        text.contains('buku') ||
        text.contains('sepatu')) {
      catGuess = 'Belanja Harian';
    }

    return {
      'qty': qty,
      'unit': unitStr,
      'qty_amount': qty * 1000.0,
      'qty_label': '$qty item total',
      'rec_amount': recAmount,
      'rec_label': 'Total belanja',
      'category': catGuess,
      'raw_message': input,
    };
  }
}
