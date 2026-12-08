import 'api_client.dart';

class TransactionApiService {
  /// Cek apakah user sudah mencatat transaksi hari ini (untuk notifikasi).
  static Future<bool> hasTransactionToday() async {
    final today = DateTime.now();
    final dateStr =
        '${today.year}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';
    try {
      final body = await ApiClient.getJson(
        ApiClient.uri(
          '/transactions',
          queryParameters: {'date_from': dateStr, 'date_to': dateStr},
        ),
      );
      final data = body['data'];
      return data is List && data.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  static Future<List<dynamic>> getTransactionsFiltered({
    String? type,
    String? source,
    String? dateFrom,
    String? dateTo,
  }) async {
    final queryParams = <String, String>{
      if (type != null) 'type': type,
      if (source != null) 'source': source,
      if (dateFrom != null) 'date_from': dateFrom,
      if (dateTo != null) 'date_to': dateTo,
    };

    final body = await ApiClient.getJson(
      ApiClient.uri('/transactions', queryParameters: queryParams),
      fallbackError: 'Gagal mengambil transaksi filter',
    );
    return (body['data'] as List<dynamic>?) ?? [];
  }

  static Future<List<dynamic>> getTransactions() async {
    final body = await ApiClient.getJson(
      ApiClient.uri('/transactions'),
      fallbackError: 'Gagal mengambil transaksi',
    );
    return (body['data'] as List<dynamic>?) ?? [];
  }

  static Future<Map<String, dynamic>> getTransactionDetail(dynamic id) async {
    final body = await ApiClient.getJson(
      ApiClient.uri('/transactions/$id'),
      fallbackError: 'Gagal mengambil detail transaksi',
    );
    return Map<String, dynamic>.from(body['data'] as Map);
  }

  static Future<Map<String, dynamic>> createTransaction({
    required String type,
    required double amount,
    required String description,
    required int categoryId,
    String? source,
    int? walletId,
    String? date,
  }) {
    return ApiClient.postJson(
      ApiClient.uri('/transactions'),
      {
        'type': type,
        'amount': amount,
        'description': description,
        'category_id': categoryId,
        if (source != null) 'source': source,
        if (walletId != null) 'wallet_id': walletId,
        if (date != null) 'date': date,
      },
      validStatusCodes: const [201],
      fallbackError: 'Gagal menyimpan transaksi',
    );
  }

  static Future<Map<String, dynamic>> updateTransaction(
    dynamic id, {
    required String type,
    required double amount,
    required String description,
    required int categoryId,
    String? source,
    int? walletId,
    String? date,
  }) {
    return ApiClient.putJson(
      ApiClient.uri('/transactions/$id'),
      {
        'type': type,
        'amount': amount,
        'description': description,
        'category_id': categoryId,
        if (source != null) 'source': source,
        if (walletId != null) 'wallet_id': walletId,
        if (date != null) 'date': date,
      },
      fallbackError: 'Gagal memperbarui transaksi',
    );
  }

  static Future<void> deleteTransaction(dynamic id) async {
    await ApiClient.deleteJson(
      ApiClient.uri('/transactions/$id'),
      fallbackError: 'Gagal menghapus transaksi',
    );
  }
}
