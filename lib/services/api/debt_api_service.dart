import 'api_client.dart';

class DebtApiService {
  static Future<Map<String, dynamic>> getDebts({
    String? type,
    String? status,
  }) async {
    final queryParams = <String, String>{
      if (type != null && type.isNotEmpty) 'type': type,
      if (status != null && status.isNotEmpty) 'status': status,
    };

    final body = await ApiClient.getJson(
      ApiClient.uri('/debts', queryParameters: queryParams),
      fallbackError: 'Gagal memuat data utang piutang',
    );

    return {
      'data': body['data'] as List<dynamic>? ?? [],
      'summary': body['summary'] as Map<String, dynamic>? ?? {},
    };
  }

  static Future<Map<String, dynamic>> createDebt({
    required String type,
    required String personName,
    required double amount,
    String? dueDate,
    String? description,
    String? date,
  }) async {
    final body = await ApiClient.postJson(
      ApiClient.uri('/debts'),
      {
        'type': type,
        'person_name': personName,
        'amount': amount,
        'date': date,
        'due_date': dueDate,
        'description': description,
      },
      validStatusCodes: const [200, 201],
      fallbackError: 'Gagal menyimpan utang/piutang',
    );
    return Map<String, dynamic>.from(body['data'] as Map);
  }

  static Future<Map<String, dynamic>> payDebt(
    int id, {
    double? amount,
    int? walletId,
    String? source,
    String? date,
    String? description,
  }) {
    final payload = <String, dynamic>{
      if (amount != null && amount > 0) 'amount': amount,
      if (walletId != null) 'wallet_id': walletId,
      if (source != null && source.isNotEmpty) 'source': source,
      if (date != null && date.isNotEmpty) 'date': date,
      if (description != null && description.isNotEmpty)
        'description': description,
    };

    return ApiClient.postJson(
      ApiClient.uri('/debts/$id/pay'),
      payload,
      validStatusCodes: const [200],
      fallbackError: 'Gagal memproses pembayaran',
    );
  }

  static Future<void> deleteDebt(int id) async {
    await ApiClient.deleteJson(
      ApiClient.uri('/debts/$id'),
      fallbackError: 'Gagal menghapus',
    );
  }
}
