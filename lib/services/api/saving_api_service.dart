import 'api_client.dart';

class SavingApiService {
  static Future<List<dynamic>> getSavings() async {
    final body = await ApiClient.getJson(
      ApiClient.uri('/savings'),
      fallbackError: 'Gagal mengambil data tabungan',
    );
    return (body['data'] as List<dynamic>?) ?? [];
  }

  static Future<Map<String, dynamic>> getSavingDetail(int id) async {
    final body = await ApiClient.getJson(
      ApiClient.uri('/savings/$id'),
      fallbackError: 'Gagal mengambil detail tabungan',
    );
    return (body['data'] as Map<String, dynamic>?) ?? {};
  }

  static Future<Map<String, dynamic>> createSaving({
    required String name,
    required double targetAmount,
    String? category,
    String? targetDate,
    String? description,
  }) async {
    final body = await ApiClient.postJson(
      ApiClient.uri('/savings'),
      {
        'name': name,
        'target_amount': targetAmount,
        'category': category,
        'target_date': targetDate,
        'description': description,
      },
      validStatusCodes: const [201],
      fallbackError: 'Gagal membuat target tabungan',
    );
    return (body['data'] as Map<String, dynamic>?) ?? {};
  }

  static Future<void> addSavingDeposit({
    required int savingId,
    required double amount,
    required String date,
    int? walletId,
    String? note,
  }) async {
    await ApiClient.postJson(
      ApiClient.uri('/savings/$savingId/deposits'),
      {
        'amount': amount,
        'date': date,
        if (walletId != null) 'wallet_id': walletId,
        'note': note,
      },
      validStatusCodes: const [201],
      fallbackError: 'Gagal menyetor tabungan',
    );
  }

  static Future<void> deleteSaving(int id) async {
    await ApiClient.deleteJson(
      ApiClient.uri('/savings/$id'),
      fallbackError: 'Gagal menghapus tabungan',
    );
  }

  static Future<List<dynamic>> getSavingDeposits(int savingId) async {
    final body = await ApiClient.getJson(
      ApiClient.uri('/savings/$savingId/deposits'),
      fallbackError: 'Gagal mengambil riwayat setoran',
    );
    return (body['data'] as List<dynamic>?) ?? [];
  }
}
