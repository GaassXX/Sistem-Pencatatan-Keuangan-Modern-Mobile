import 'dart:convert';
import 'dart:io';

import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;

import 'api_client.dart';

/// Exception khusus ketika akun login menggunakan email/password belum diverifikasi OTP.
class EmailNotVerifiedException implements Exception {
  final String email;
  final String message;

  const EmailNotVerifiedException({
    required this.email,
    required this.message,
  });

  @override
  String toString() => message;
}

class AuthApiService {
  /// Web Client ID Google OAuth 2.0 (publik, BUKAN Client Secret).
  /// Dapat di-override saat build via:
  ///   flutter build apk --dart-define=GOOGLE_WEB_CLIENT_ID=xxx.apps.googleusercontent.com
  static const String googleWebClientId = String.fromEnvironment(
    'GOOGLE_WEB_CLIENT_ID',
    defaultValue:
        '1087554254043-7onksp38qbb71t3lqps8mjves41hvslj.apps.googleusercontent.com',
  );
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

    final data = body['data'] is Map
        ? Map<String, dynamic>.from(body['data'] as Map)
        : <String, dynamic>{};

    final requiresVerification = data['requires_verification'] == true;
    final token = data['token']?.toString();
    if (!requiresVerification && token != null && token.isNotEmpty) {
      await ApiClient.saveToken(token);
    }

    if (body['message'] != null) {
      data['message'] = body['message'].toString();
    }
    return data;
  }

  static Future<Map<String, dynamic>> login(
    String email,
    String password,
  ) async {
    final response = await http.post(
      ApiClient.uri('/auth/login'),
      headers: ApiClient.headers(withAuth: false, jsonContent: true),
      body: jsonEncode({
        'email': email,
        'password': password,
      }),
    );
    final body = ApiClient.decodeBody(response.body);

    if (response.statusCode == 200 && body['success'] == true) {
      final userToken = body['data']['token'] as String;
      await ApiClient.saveToken(userToken);
      return body;
    }

    final dataMap = body['data'] is Map ? body['data'] as Map : null;
    final isUnverified = response.statusCode == 403 &&
        (body['error_code'] == 'EMAIL_NOT_VERIFIED' ||
            body['requires_verification'] == true ||
            dataMap?['requires_verification'] == true);

    if (isUnverified) {
      final targetEmail =
          dataMap?['email']?.toString().trim().isNotEmpty == true
              ? dataMap!['email'].toString().trim()
              : email.trim();
      throw EmailNotVerifiedException(
        email: targetEmail,
        message: body['message']?.toString() ??
            'Email belum diverifikasi. Silakan masukkan kode OTP yang dikirim ke email Anda.',
      );
    }

    ApiClient.throwResponseError(body, 'Login gagal');
  }

  static Future<Map<String, dynamic>> verifyEmail(
    String email,
    String code,
  ) async {
    final body = await ApiClient.postJson(
      ApiClient.uri('/auth/verify-email'),
      {
        'email': email.trim(),
        'code': code.trim(),
      },
      withAuth: false,
      validStatusCodes: const [200],
      fallbackError: 'Verifikasi email gagal',
    );

    final data = body['data'];
    final userToken = data is Map ? data['token']?.toString() : null;
    if (userToken == null || userToken.isEmpty) {
      throw Exception('Token sesi dari server tidak ditemukan');
    }
    await ApiClient.saveToken(userToken);
    return body;
  }

  static Future<Map<String, dynamic>> resendOtp(
    String email,
    String purpose,
  ) {
    return ApiClient.postJson(
      ApiClient.uri('/auth/resend-otp'),
      {
        'email': email.trim(),
        'purpose': purpose,
      },
      withAuth: false,
      validStatusCodes: const [200],
      fallbackError: 'Gagal mengirim ulang kode OTP',
    );
  }

  static Future<Map<String, dynamic>> forgotPassword(String email) {
    return ApiClient.postJson(
      ApiClient.uri('/auth/forgot-password'),
      {
        'email': email.trim(),
      },
      withAuth: false,
      validStatusCodes: const [200],
      fallbackError: 'Gagal mengirim kode OTP reset password',
    );
  }

  static Future<Map<String, dynamic>> resetPassword(
    String email,
    String code,
    String newPassword,
  ) {
    return ApiClient.postJson(
      ApiClient.uri('/auth/reset-password'),
      {
        'email': email.trim(),
        'code': code.trim(),
        'new_password': newPassword,
      },
      withAuth: false,
      validStatusCodes: const [200],
      fallbackError: 'Gagal mengatur ulang password',
    );
  }

  static Future<Map<String, dynamic>> loginWithGoogle(String idToken) async {
    final body = await ApiClient.postJson(
      ApiClient.uri('/auth/google'),
      {
        'id_token': idToken,
      },
      withAuth: false,
      validStatusCodes: const [200],
      fallbackError: 'Login dengan Google gagal',
    );

    final data = body['data'];
    final userToken = data is Map ? data['token']?.toString() : null;
    if (userToken == null || userToken.isEmpty) {
      throw Exception('Token sesi dari server tidak ditemukan');
    }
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
    String? emailOtp,
  }) {
    final payload = <String, dynamic>{
      'name': name.trim(),
      'email': email.trim(),
      if (emailOtp != null && emailOtp.trim().isNotEmpty)
        'email_otp': emailOtp.trim(),
    };

    return ApiClient.putJson(
      ApiClient.uri('/auth/me'),
      payload,
      parseValidationErrors: true,
      fallbackError: 'Gagal memperbarui profil',
    );
  }

  static Future<Map<String, dynamic>> requestEmailChangeOtp(String newEmail) {
    return ApiClient.postJson(
      ApiClient.uri('/auth/me/request-email-change'),
      {
        'new_email': newEmail.trim(),
      },
      withAuth: true,
      validStatusCodes: const [200],
      fallbackError: 'Gagal mengirim kode OTP ke email baru',
    );
  }

  static Future<Map<String, dynamic>> changePassword({
    required String currentPassword,
    required String newPassword,
    required String newPasswordConfirmation,
  }) {
    return ApiClient.postJson(
      ApiClient.uri('/auth/change-password'),
      {
        'current_password': currentPassword,
        'new_password': newPassword,
        'new_password_confirmation': newPasswordConfirmation,
      },
      withAuth: true,
      validStatusCodes: const [200],
      fallbackError: 'Gagal mengubah kata sandi',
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

  static Future<Map<String, dynamic>> deleteAccount({
    String? password,
    required String confirmText,
  }) async {
    final res = await ApiClient.deleteJson(
      ApiClient.uri('/auth/me'),
      payload: {
        'confirm_text': confirmText.trim(),
        if (password != null && password.isNotEmpty) 'password': password,
      },
      fallbackError: 'Gagal menghapus akun',
    );

    try {
      final googleSignIn = GoogleSignIn();
      await googleSignIn.disconnect();
      await googleSignIn.signOut();
    } catch (_) {
      try {
        await GoogleSignIn().signOut();
      } catch (_) {}
    }
    await ApiClient.clearToken();
    return res;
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
      try {
        await GoogleSignIn().signOut();
      } catch (_) {
        // Abaikan jika Google Sign-In belum aktif atau gagal sign out
      }
      await ApiClient.clearToken();
    }
  }
}
