class ChatMessage {
  final String text;
  final bool isUser;
  final DateTime timestamp;
  final String? imagePath;
  final Map<String, dynamic>? transactionData;
  final Map<String, dynamic>? confirmationData;
  final Map<String, dynamic>? draftData;
  final bool isError;
  bool isCancelled;
  bool isDraftSaved;
  bool isDraftDiscarded;

  ChatMessage({
    required this.text,
    required this.isUser,
    required this.timestamp,
    this.imagePath,
    this.transactionData,
    this.confirmationData,
    this.draftData,
    this.isError = false,
    this.isCancelled = false,
    this.isDraftSaved = false,
    this.isDraftDiscarded = false,
  });
}
