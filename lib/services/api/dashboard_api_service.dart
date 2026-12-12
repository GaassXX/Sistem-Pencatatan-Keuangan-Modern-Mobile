import 'api_client.dart';

class DashboardApiService {
  static const String _dashboardSummaryQuery = r'''
    query DashboardSummary {
      dashboardSummary {
        totalBalance
        monthlyIncome
        monthlyExpense
        wallets {
          id
          name
          type
          balance
          icon
          color
        }
        recentTransactions {
          id
          amount
          type
          description
          transactionDate
          category {
            id
            name
            type
            icon
            color
          }
          wallet {
            id
            name
            type
            balance
            icon
            color
          }
        }
      }
    }
  ''';

  static Future<Map<String, dynamic>> getDashboardStats() {
    return ApiClient.getJson(
      ApiClient.uri('/dashboard/stats'),
      fallbackError: 'Gagal mengambil dashboard',
    );
  }

  static Future<Map<String, dynamic>> getDashboardChart() {
    return ApiClient.getJson(
      ApiClient.uri('/dashboard/chart'),
      fallbackError: 'Gagal mengambil chart',
    );
  }

  /// Mengambil ringkasan dashboard melalui endpoint POST /graphql
  /// (Strawberry GraphQL) dengan fallback otomatis ke endpoint REST
  /// `/api/dashboard/stats` apabila terjadi gangguan jaringan atau skema.
  static Future<Map<String, dynamic>> fetchDashboardViaGraphql() async {
    try {
      final gqlData = await ApiClient.postGraphql(
        _dashboardSummaryQuery,
        timeout: const Duration(seconds: 6),
        fallbackError: 'Gagal mengambil ringkasan dashboard via GraphQL',
      );

      final rawSummary = gqlData['dashboardSummary'];
      if (rawSummary is! Map) {
        throw Exception('Respons GraphQL dashboardSummary tidak valid');
      }
      final summary = Map<String, dynamic>.from(rawSummary);

      final totalBalance = _toDouble(summary['totalBalance']);
      final monthlyIncome = _toDouble(summary['monthlyIncome']);
      final monthlyExpense = _toDouble(summary['monthlyExpense']);

      final rawWallets = summary['wallets'] is List
          ? summary['wallets'] as List
          : const <dynamic>[];
      final wallets = rawWallets.whereType<Map>().map((raw) {
        final w = Map<String, dynamic>.from(raw);
        final bal = _toDouble(w['balance']);
        return <String, dynamic>{
          'id': w['id'],
          'name': w['name'] ?? 'Dompet',
          'type': w['type'] ?? 'cash',
          'initial_balance': bal,
          'current_balance': bal,
          'balance': bal,
          'icon': w['icon'] ?? 'cash',
          'color': w['color'] ?? '#10B981',
          'is_archived': false,
        };
      }).toList();

      final rawTxs = summary['recentTransactions'] is List
          ? summary['recentTransactions'] as List
          : const <dynamic>[];
      final recentTransactions = rawTxs.whereType<Map>().map((raw) {
        final tx = Map<String, dynamic>.from(raw);
        final cat = tx['category'] is Map
            ? Map<String, dynamic>.from(tx['category'] as Map)
            : null;
        final wallet = tx['wallet'] is Map
            ? Map<String, dynamic>.from(tx['wallet'] as Map)
            : null;
        final dateStr = tx['transactionDate']?.toString();
        return <String, dynamic>{
          'id': tx['id'],
          'amount': _toDouble(tx['amount']),
          'type': tx['type']?.toString() ?? 'expense',
          'description': tx['description']?.toString() ?? '',
          'date': dateStr,
          'transaction_date': dateStr,
          'category': cat?['name']?.toString() ?? '-',
          'category_id': cat?['id'],
          'category_icon': cat?['icon']?.toString(),
          'category_color': cat?['color']?.toString(),
          'wallet_id': wallet?['id'],
          'wallet_name': wallet?['name']?.toString() ?? 'Dompet',
          'source': wallet?['type']?.toString() ?? 'cash',
          'status': 'approved',
        };
      }).toList();

      return <String, dynamic>{
        'success': true,
        'source': 'graphql',
        'data': <String, dynamic>{
          'balance': totalBalance,
          'total_balance': totalBalance,
          'net_balance': totalBalance,
          'month_income': monthlyIncome,
          'monthly_income': monthlyIncome,
          'month_expense': monthlyExpense,
          'monthly_expense': monthlyExpense,
          'month_net': monthlyIncome - monthlyExpense,
          'wallets': wallets,
          'recent_transactions': recentTransactions,
        },
      };
    } catch (_) {
      final restResponse = await getDashboardStats();
      return <String, dynamic>{
        ...restResponse,
        'source': 'rest_fallback',
      };
    }
  }

  static double _toDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '0') ?? 0.0;
  }
}
