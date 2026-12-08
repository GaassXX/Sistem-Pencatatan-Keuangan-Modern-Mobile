import 'api_client.dart';

class DashboardApiService {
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
}
