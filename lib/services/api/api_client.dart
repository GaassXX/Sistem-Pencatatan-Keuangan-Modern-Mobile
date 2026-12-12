import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Pusat konfigurasi HTTP client, manajemen token autentikasi,
/// serta parsing respons dan error standar untuk seluruh layanan API.
class ApiClient {
  // URL backend. Untuk perangkat fisik pakai: adb reverse tcp:8000 tcp:8000
  // lalu tetap gunakan 127.0.0.1. Untuk emulator ganti ke 10.0.2.2:8000.
  static const String baseUrl = 'http://127.0.0.1:8000/api';

  static const String _tokenKey = 'auth_token';
  static const FlutterSecureStorage _secureStorage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );
  static String? token;

  /// Menyimpan token autentikasi ke secure storage terenkripsi (Keystore/Keychain).
  static Future<void> saveToken(String newToken) async {
    token = newToken;
    try {
      await _secureStorage.write(key: _tokenKey, value: newToken);
      // Hapus sisa token plaintext lama jika masih ada
      final prefs = await SharedPreferences.getInstance();
      if (prefs.containsKey(_tokenKey)) {
        await prefs.remove(_tokenKey);
      }
    } catch (_) {}
  }

  /// Membaca token autentikasi terenkripsi (dengan migrasi otomatis dari SharedPreferences lama).
  static Future<String?> loadToken() async {
    try {
      String? stored = await _secureStorage.read(key: _tokenKey);
      if (stored == null || stored.isEmpty) {
        final prefs = await SharedPreferences.getInstance();
        final legacy = prefs.getString(_tokenKey);
        if (legacy != null && legacy.isNotEmpty) {
          await _secureStorage.write(key: _tokenKey, value: legacy);
          await prefs.remove(_tokenKey);
          stored = legacy;
        }
      }
      token = stored;
      return token;
    } catch (_) {
      return null;
    }
  }

  /// Menghapus token dari memory, secure storage, dan legacy storage.
  static Future<void> clearToken() async {
    token = null;
    try {
      await _secureStorage.delete(key: _tokenKey);
    } catch (_) {}
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_tokenKey);
    } catch (_) {}
  }

  static Uri uri(String path, {Map<String, String>? queryParameters}) {
    final base = Uri.parse('$baseUrl$path');
    if (queryParameters == null || queryParameters.isEmpty) {
      return base;
    }
    return base.replace(queryParameters: queryParameters);
  }

  static Uri graphqlUri() {
    return Uri.parse(baseUrl).resolve('/graphql');
  }

  static Map<String, String> headers({
    bool withAuth = true,
    bool jsonContent = false,
    String? customToken,
  }) {
    final activeToken = customToken ?? token;
    return {
      'Accept': 'application/json',
      if (jsonContent) 'Content-Type': 'application/json',
      if (withAuth) 'Authorization': 'Bearer $activeToken',
    };
  }

  static Map<String, dynamic> decodeBody(String responseBody) {
    final decoded = jsonDecode(responseBody);
    if (decoded is Map<String, dynamic>) {
      return decoded;
    }
    if (decoded is Map) {
      return Map<String, dynamic>.from(decoded);
    }
    return <String, dynamic>{};
  }

  static Never throwResponseError(
    Map<String, dynamic> body,
    String fallbackMessage, {
    bool parseValidationErrors = false,
  }) {
    if (parseValidationErrors && body['errors'] is Map) {
      final errors = (body['errors'] as Map)
          .values
          .whereType<List>()
          .where((list) => list.isNotEmpty)
          .map((list) => list.first.toString())
          .join('\n');
      if (errors.isNotEmpty) {
        throw Exception(errors);
      }
    }
    throw Exception(body['message'] ?? fallbackMessage);
  }

  static Future<Map<String, dynamic>> getJson(
    Uri targetUri, {
    bool withAuth = true,
    String fallbackError = 'Permintaan gagal',
  }) async {
    final response = await http.get(
      targetUri,
      headers: headers(withAuth: withAuth),
    );
    final body = decodeBody(response.body);

    if (response.statusCode == 200 && body['success'] == true) {
      return body;
    }
    throwResponseError(body, fallbackError);
  }

  static Future<Map<String, dynamic>> postJson(
    Uri targetUri,
    Map<String, dynamic> payload, {
    bool withAuth = true,
    List<int> validStatusCodes = const [200, 201],
    bool parseValidationErrors = false,
    String fallbackError = 'Permintaan gagal',
  }) async {
    final response = await http.post(
      targetUri,
      headers: headers(withAuth: withAuth, jsonContent: true),
      body: jsonEncode(payload),
    );
    final body = decodeBody(response.body);

    if (validStatusCodes.contains(response.statusCode) &&
        body['success'] == true) {
      return body;
    }
    throwResponseError(
      body,
      fallbackError,
      parseValidationErrors: parseValidationErrors,
    );
  }

  static Future<Map<String, dynamic>> postGraphql(
    String query, {
    Map<String, dynamic>? variables,
    bool withAuth = true,
    Duration? timeout,
    String fallbackError = 'Permintaan GraphQL gagal',
  }) async {
    final payload = <String, dynamic>{
      'query': query,
      if (variables != null) 'variables': variables,
    };
    final futureResponse = http.post(
      graphqlUri(),
      headers: headers(withAuth: withAuth, jsonContent: true),
      body: jsonEncode(payload),
    );
    final response = timeout != null
        ? await futureResponse.timeout(timeout)
        : await futureResponse;
    final body = decodeBody(response.body);

    final rawErrors = body['errors'];
    if (rawErrors is List && rawErrors.isNotEmpty) {
      final firstError = rawErrors.first;
      if (firstError is Map && firstError['message'] != null) {
        throw Exception(firstError['message'].toString());
      }
      throw Exception(fallbackError);
    }

    if (response.statusCode == 200 && body['data'] is Map) {
      return Map<String, dynamic>.from(body['data'] as Map);
    }
    throwResponseError(body, fallbackError);
  }

  static Future<Map<String, dynamic>> putJson(
    Uri targetUri,
    Map<String, dynamic> payload, {
    bool withAuth = true,
    bool parseValidationErrors = false,
    String fallbackError = 'Permintaan gagal',
  }) async {
    final response = await http.put(
      targetUri,
      headers: headers(withAuth: withAuth, jsonContent: true),
      body: jsonEncode(payload),
    );
    final body = decodeBody(response.body);

    if (response.statusCode == 200 && body['success'] == true) {
      return body;
    }
    throwResponseError(
      body,
      fallbackError,
      parseValidationErrors: parseValidationErrors,
    );
  }

  static Future<Map<String, dynamic>> deleteJson(
    Uri targetUri, {
    bool withAuth = true,
    Map<String, dynamic>? payload,
    String fallbackError = 'Gagal menghapus data',
  }) async {
    final response = await http.delete(
      targetUri,
      headers: headers(withAuth: withAuth, jsonContent: payload != null),
      body: payload != null ? jsonEncode(payload) : null,
    );
    final body = decodeBody(response.body);

    if (response.statusCode == 200 && body['success'] == true) {
      return body;
    }
    throwResponseError(body, fallbackError);
  }

  static Future<Map<String, dynamic>> multipartPost(
    Uri targetUri, {
    required String fieldName,
    required File file,
    bool parseValidationErrors = false,
    Duration? timeout,
    String fallbackError = 'Gagal mengunggah berkas',
  }) async {
    final request = http.MultipartRequest('POST', targetUri);
    request.headers.addAll(headers());
    request.files.add(await http.MultipartFile.fromPath(fieldName, file.path));

    final futureResponse = request.send().then(http.Response.fromStream);
    final response = timeout != null
        ? await futureResponse.timeout(timeout)
        : await futureResponse;
    final body = decodeBody(response.body);

    if (response.statusCode == 200 && body['success'] == true) {
      return body;
    }
    throwResponseError(
      body,
      fallbackError,
      parseValidationErrors: parseValidationErrors,
    );
  }
}
