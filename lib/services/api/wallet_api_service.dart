import 'api_client.dart';

class WalletApiService {
  static Future<Map<String, dynamic>> getWallets({
    bool includeArchived = false,
  }) async {
    final body = await ApiClient.getJson(
      ApiClient.uri(
        '/wallets',
        queryParameters: includeArchived ? {'include_archived': '1'} : null,
      ),
      fallbackError: 'Gagal mengambil data dompet',
    );
    return (body['data'] as Map<String, dynamic>?) ?? {};
  }

  static Future<Map<String, dynamic>> createWallet({
    required String name,
    required String type,
    double initialBalance = 0,
    String? color,
    String? icon,
  }) async {
    final body = await ApiClient.postJson(
      ApiClient.uri('/wallets'),
      {
        'name': name,
        'type': type,
        'initial_balance': initialBalance,
        'color': color ?? '#10B981',
        'icon': icon ?? 'cash',
      },
      validStatusCodes: const [201],
      fallbackError: 'Gagal menambahkan dompet',
    );
    return (body['data'] as Map<String, dynamic>?) ?? {};
  }

  static Future<Map<String, dynamic>> updateWallet(
    int id, {
    required String name,
    required String type,
    String? color,
    String? icon,
  }) async {
    final body = await ApiClient.putJson(
      ApiClient.uri('/wallets/$id'),
      {
        'name': name,
        'type': type,
        if (color != null) 'color': color,
        if (icon != null) 'icon': icon,
      },
      fallbackError: 'Gagal memperbarui dompet',
    );
    return (body['data'] as Map<String, dynamic>?) ?? {};
  }

  static Future<Map<String, dynamic>> archiveWallet(
    int id, {
    int? transferToWalletId,
  }) {
    return ApiClient.postJson(
      ApiClient.uri('/wallets/$id/archive'),
      {
        if (transferToWalletId != null)
          'transfer_to_wallet_id': transferToWalletId,
      },
      validStatusCodes: const [200],
      fallbackError: 'Gagal mengarsipkan dompet',
    );
  }

  static Future<Map<String, dynamic>> transferWallet({
    required int fromWalletId,
    required int toWalletId,
    required double amount,
    double adminFee = 0,
    bool allowNegative = false,
    String? notes,
    DateTime? date,
  }) {
    return ApiClient.postJson(
      ApiClient.uri('/wallets/transfer'),
      {
        'from_wallet_id': fromWalletId,
        'to_wallet_id': toWalletId,
        'amount': amount,
        'admin_fee': adminFee,
        'allow_negative': allowNegative,
        'notes': notes,
        if (date != null) 'date': date.toIso8601String(),
      },
      validStatusCodes: const [201],
      fallbackError: 'Gagal melakukan transfer antar dompet',
    );
  }

  static Future<Map<String, dynamic>> adjustWalletBalance(
    int id,
    double newBalance, {
    String? notes,
  }) {
    return ApiClient.postJson(
      ApiClient.uri('/wallets/$id/adjust'),
      {
        'new_balance': newBalance,
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      },
      validStatusCodes: const [200],
      fallbackError: 'Gagal menyesuaikan saldo',
    );
  }

  static Future<Map<String, dynamic>> getWalletTransactions(int id) async {
    final body = await ApiClient.getJson(
      ApiClient.uri('/wallets/$id/transactions'),
      fallbackError: 'Gagal mengambil mutasi dompet',
    );
    final data = body['data'];
    if (data is List) {
      return {'transactions': data};
    } else if (data is Map<String, dynamic>) {
      return data;
    }
    return {'transactions': []};
  }
}
