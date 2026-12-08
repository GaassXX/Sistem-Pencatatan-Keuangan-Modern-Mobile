import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'api_client.dart';

class ReportApiService {
  static Future<File> downloadReport({
    required int year,
    int? month,
    required String format, // 'pdf' or 'excel'
  }) async {
    final queryParams = <String, String>{
      'year': year.toString(),
      'format': format,
      if (month != null && month > 0) 'month': month.toString(),
    };

    final headers = {
      'Accept': '*/*',
      'Authorization': 'Bearer ${ApiClient.token}',
    };

    var response = await http.get(
      ApiClient.uri('/reports/export', queryParameters: queryParams),
      headers: headers,
    );

    // Kompatibilitas dengan instalasi backend yang meletakkan rute di bawah /auth.
    if (response.statusCode == 404) {
      response = await http.get(
        ApiClient.uri('/auth/reports/export', queryParameters: queryParams),
        headers: headers,
      );
    }

    if (response.statusCode == 200) {
      final lower = format.toLowerCase();
      final ext = (lower == 'excel' || lower == 'xlsx') ? 'xlsx' : 'pdf';
      final fileName = month != null && month > 0
          ? 'Laporan_Keuangan_${month}_$year.$ext'
          : 'Laporan_Keuangan_Tahun_$year.$ext';

      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/$fileName');
      await file.writeAsBytes(response.bodyBytes);
      return file;
    }

    throw Exception(
      'Gagal mengunduh laporan (Status ${response.statusCode})',
    );
  }
}
