class ChatMessage {
  final String text;
  final bool isUser;
  final DateTime timestamp;
  final Map<String, dynamic>? transactionData;
  final Map<String, dynamic>? confirmationData;
  final bool isError;
  bool isCancelled;

  ChatMessage({
    required this.text,
    required this.isUser,
    required this.timestamp,
    this.transactionData,
    this.confirmationData,
    this.isError = false,
    this.isCancelled = false,
  });
}
