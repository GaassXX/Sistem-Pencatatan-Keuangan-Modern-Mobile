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
}
