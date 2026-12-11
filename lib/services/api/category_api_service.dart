import 'api_client.dart';

class CategoryApiService {
  static Future<List<dynamic>> getCategories(String type) async {
    final body = await ApiClient.getJson(
      ApiClient.uri('/categories', queryParameters: {'type': type}),
      fallbackError: 'Gagal mengambil kategori',
    );
    return (body['data'] as List<dynamic>?) ?? [];
  }

  static Future<Map<String, dynamic>> createCategory({
    required String name,
    required String type,
    String? icon,
    String? color,
  }) {
    return ApiClient.postJson(
      ApiClient.uri('/categories'),
      {
        'name': name,
        'type': type,
        if (icon != null && icon.isNotEmpty) 'icon': icon,
        if (color != null && color.isNotEmpty) 'color': color,
      },
      validStatusCodes: const [200, 201],
      fallbackError: 'Gagal membuat kategori',
    );
  }

  static Future<Map<String, dynamic>> updateCategory(
    int id, {
    required String name,
    required String type,
    String? icon,
    String? color,
  }) {
    return ApiClient.putJson(
      ApiClient.uri('/categories/$id'),
      {
        'name': name,
        'type': type,
        if (icon != null && icon.isNotEmpty) 'icon': icon,
        if (color != null && color.isNotEmpty) 'color': color,
      },
      fallbackError: 'Gagal memperbarui kategori',
    );
  }

  static Future<void> deleteCategory(int id) async {
    await ApiClient.deleteJson(
      ApiClient.uri('/categories/$id'),
      fallbackError: 'Gagal menghapus kategori',
    );
  }
}
