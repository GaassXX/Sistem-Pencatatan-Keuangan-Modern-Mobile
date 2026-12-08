import 'api_client.dart';

class BudgetApiService {
  static Future<Map<String, dynamic>> getBudgets() async {
    final body = await ApiClient.getJson(
      ApiClient.uri('/budgets'),
      fallbackError: 'Gagal mengambil data anggaran',
    );
    return (body['data'] as Map<String, dynamic>?) ?? {};
  }

  static Future<Map<String, dynamic>> setBudget({
    required int categoryId,
    required double limitAmount,
    String period = 'monthly',
  }) async {
    final body = await ApiClient.postJson(
      ApiClient.uri('/budgets'),
      {
        'category_id': categoryId,
        'limit_amount': limitAmount,
        'period': period,
      },
      validStatusCodes: const [201],
      fallbackError: 'Gagal menyimpan anggaran',
    );
    return (body['data'] as Map<String, dynamic>?) ?? {};
  }

  static Future<void> deleteBudget(int id) async {
    await ApiClient.deleteJson(
      ApiClient.uri('/budgets/$id'),
      fallbackError: 'Gagal menghapus anggaran',
    );
  }
}
