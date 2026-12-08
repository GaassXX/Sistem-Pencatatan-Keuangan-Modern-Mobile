import 'dart:io';

import 'api_client.dart';

class ChatBotApiService {
  static Future<Map<String, dynamic>> sendChatMessage(String message) {
    return ApiClient.postJson(
      ApiClient.uri('/chat-bot/parse-and-save'),
      {'message': message},
      validStatusCodes: const [200],
      fallbackError: 'Format pesan tidak dikenali atau gagal diproses',
    );
  }

  static Future<Map<String, dynamic>> scanReceipt(File imageFile) {
    return ApiClient.multipartPost(
      ApiClient.uri('/chat-bot/scan-receipt'),
      fieldName: 'file',
      file: imageFile,
      timeout: const Duration(seconds: 45),
      fallbackError: 'Gagal memindai struk atau screenshot',
    );
  }
}
