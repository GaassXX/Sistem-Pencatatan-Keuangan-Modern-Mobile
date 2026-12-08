import 'dart:io';

import 'package:http/http.dart' as http;

import 'api_client.dart';

class AuthApiService {
  /// Memeriksa apakah ada sesi login yang valid saat cold start.
  static Future<bool> checkSession() async {
    final savedToken = await ApiClient.loadToken();
    if (savedToken == null || savedToken.isEmpty) {
      return false;
    }

    try {
      final response = await http
          .get(
            ApiClient.uri('/auth/me'),
            headers: ApiClient.headers(customToken: savedToken),
          )
          .timeout(const Duration(seconds: 4));

      final body = ApiClient.decodeBody(response.body);

      if (response.statusCode == 200 && body['success'] == true) {
        ApiClient.token = savedToken;
        return true;
      }

      if (response.statusCode == 401 ||
          (body['message'] != null &&
              body['message']
                  .toString()
                  .toLowerCase()
                  .contains('unauthenticated'))) {
        await ApiClient.clearToken();
        return false;
      }

      return true;
    } catch (_) {
      // Jika terjadi timeout / server lokal offline / masalah koneksi dev,
      // tetap izinkan user masuk menggunakan token tersimpan agar tidak ter-kick.
      ApiClient.token = savedToken;
      return true;
    }
  }

  static Future<Map<String, dynamic>> register({
    required String name,
    required String email,
    required String password,
    required String passwordConfirmation,
  }) async {
    final body = await ApiClient.postJson(
      ApiClient.uri('/auth/register'),
      {
        'name': name,
        'email': email,
        'password': password,
        'password_confirmation': passwordConfirmation,
        'account_type': 'independent',
      },
      withAuth: false,
      validStatusCodes: const [201],
      fallbackError: 'Registrasi gagal',
    );

    final data = Map<String, dynamic>.from(body['data'] as Map);
    ApiClient.token = data['token']?.toString();
    return data;
  }

  static Future<Map<String, dynamic>> login(
    String email,
    String password,
  ) async {
    final body = await ApiClient.postJson(
      ApiClient.uri('/auth/login'),
      {
        'email': email,
        'password': password,
      },
      withAuth: false,
      validStatusCodes: const [200],
      fallbackError: 'Login gagal',
    );

    final userToken = body['data']['token'] as String;
    await ApiClient.saveToken(userToken);
    return body;
  }

  static Future<Map<String, dynamic>> getProfile() {
    return ApiClient.getJson(
      ApiClient.uri('/auth/me'),
      fallbackError: 'Gagal mengambil profile',
    );
  }

  static Future<Map<String, dynamic>> updateProfile({
    required String name,
    required String email,
    String? password,
  }) {
    final payload = <String, dynamic>{
      'name': name,
      'email': email,
      if (password != null && password.trim().isNotEmpty)
        'password': password.trim(),
    };

    return ApiClient.putJson(
      ApiClient.uri('/auth/me'),
      payload,
      parseValidationErrors: true,
      fallbackError: 'Gagal memperbarui profil',
    );
  }

  static String getFullAvatarUrl(String? avatarUrl) {
    if (avatarUrl == null || avatarUrl.isEmpty) return '';
    if (avatarUrl.startsWith('http://') || avatarUrl.startsWith('https://')) {
      return avatarUrl;
    }
    final host = ApiClient.baseUrl.replaceAll('/api', '');
    return '$host$avatarUrl';
  }

  static Future<Map<String, dynamic>> uploadAvatar(File imageFile) {
    return ApiClient.multipartPost(
      ApiClient.uri('/auth/me/avatar'),
      fieldName: 'file',
      file: imageFile,
      parseValidationErrors: true,
      fallbackError: 'Gagal mengunggah foto profil',
    );
  }

  static Future<Map<String, dynamic>> deleteAvatar() {
    return ApiClient.deleteJson(
      ApiClient.uri('/auth/me/avatar'),
      fallbackError: 'Gagal menghapus foto profil',
    );
  }

  static Future<void> logout() async {
    try {
      if (ApiClient.token != null) {
        await http.post(
          ApiClient.uri('/auth/logout'),
          headers: ApiClient.headers(),
        );
      }
    } catch (_) {
      // Tetap lanjutkan pembersihan token lokal meski server offline
    } finally {
      await ApiClient.clearToken();
    }
  }
}
