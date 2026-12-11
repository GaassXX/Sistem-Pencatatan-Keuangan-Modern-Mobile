import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../constants/app_colors.dart';
import '../models/chat_message.dart';
import '../services/api_service.dart';
import '../services/notification_service.dart';
import '../services/permission_service.dart';
import '../utils/category_helper.dart';
import '../utils/chat_nominal_parser.dart';
import '../widgets/chat_bot/chat_confirmation_card.dart';
import '../widgets/chat_bot/chat_input_bar.dart';
import '../widgets/chat_bot/chat_receipt_draft_card.dart';
import '../widgets/chat_bot/chat_scan_source_sheet.dart';
import '../widgets/chat_bot/chat_transaction_card.dart';
import '../widgets/chat_bot/chat_user_bubble.dart';
import '../widgets/chat_bot/chat_welcome_bubble.dart';
import 'add_transaction_page.dart';

export '../models/chat_message.dart';

class ChatBotPage extends StatefulWidget {
  const ChatBotPage({super.key});

  @override
  State<ChatBotPage> createState() => _ChatBotPageState();
}

class _ChatBotPageState extends State<ChatBotPage> {
  static const Color _primaryBrand = Color(0xFF5B4DFF);

  final TextEditingController _textController = TextEditingController();
  final FocusNode _inputFocusNode = FocusNode();
  final ScrollController _scrollController = ScrollController();
  final ImagePicker _imagePicker = ImagePicker();

  final List<ChatMessage> _messages = [];
  final List<String> _tempReceiptPaths = [];
  final ValueNotifier<int> _messagesVersion = ValueNotifier<int>(0);
  final ValueNotifier<bool> _isSending = ValueNotifier<bool>(false);
  final ValueNotifier<String> _sendingStatusText =
      ValueNotifier<String>('Bot sedang memproses transaksi...');
  final ValueNotifier<bool> _hasInputText = ValueNotifier<bool>(false);
  final ValueNotifier<String> _userName = ValueNotifier<String>('Sobat FinChat');
  final ValueNotifier<List<Map<String, dynamic>>> _activeWallets =
      ValueNotifier<List<Map<String, dynamic>>>(const []);
  final ValueNotifier<List<Map<String, dynamic>>> _expenseCategories =
      ValueNotifier<List<Map<String, dynamic>>>(const []);
  final ValueNotifier<List<Map<String, dynamic>>> _incomeCategories =
      ValueNotifier<List<Map<String, dynamic>>>(const []);

  @override
  void initState() {
    super.initState();
    _textController.addListener(_onInputChanged);
    _loadUserProfile();
    _loadDraftReferenceData();
    _initWelcomeMessage();
  }

  void _onInputChanged() {
    final hasText = _textController.text.trim().isNotEmpty;
    if (_hasInputText.value != hasText) {
      _hasInputText.value = hasText;
    }
  }

  Future<void> _loadUserProfile() async {
    try {
      final res = await ApiService.getProfile();
      final user = res['data'] ?? res['user'];
      if (user != null && user['name'] != null && mounted) {
        _userName.value = user['name'].toString().split(' ').first;
      }
    } catch (_) {
      // Fallback tetap menggunakan default
    }
  }

  Future<void> _loadDraftReferenceData() async {
    await Future.wait([
      _loadActiveWallets(),
      _loadCategories(),
    ]);
  }

  Future<void> _loadActiveWallets() async {
    try {
      final data = await ApiService.getWallets(includeArchived: false);
      final rawList = data['wallets'];
      if (rawList is List && mounted) {
        _activeWallets.value = rawList
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .where((w) => w['is_archived'] != true)
            .toList(growable: false);
      }
    } catch (_) {
      // Tetap biarkan kosong; akan dicoba muat ulang saat scan
    }
  }

  Future<void> _loadCategories() async {
    try {
      final results = await Future.wait([
        ApiService.getCategories('expense'),
        ApiService.getCategories('income'),
      ]);
      if (!mounted) return;
      _expenseCategories.value = results[0]
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList(growable: false);
      _incomeCategories.value = results[1]
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList(growable: false);
    } catch (_) {
      // Tetap biarkan kosong; akan dicoba muat ulang saat scan
    }
  }

  void _initWelcomeMessage() {
    _messages.add(
      ChatMessage(
        text:
            'Halo! Ketik transaksi santai, tap template kilat, atau scan struk / m-banking di bawah:',
        isUser: false,
        timestamp: DateTime.now(),
      ),
    );
  }

  void _notifyMessagesChanged() {
    _messagesVersion.value++;
  }

  void _deleteTempFileSilently(String path) {
    try {
      final file = File(path);
      if (file.existsSync()) {
        file.deleteSync();
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    for (final path in _tempReceiptPaths) {
      _deleteTempFileSilently(path);
    }
    _tempReceiptPaths.clear();
    _textController.removeListener(_onInputChanged);
    _textController.dispose();
    _inputFocusNode.dispose();
    _scrollController.dispose();
    _messagesVersion.dispose();
    _isSending.dispose();
    _sendingStatusText.dispose();
    _hasInputText.dispose();
    _userName.dispose();
    _activeWallets.dispose();
    _expenseCategories.dispose();
    _incomeCategories.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _sendMessage([String? presetText]) async {
    final text = (presetText ?? _textController.text).trim();
    if (text.isEmpty || _isSending.value) return;

    if (presetText == null) {
      _textController.clear();
    }

    _messages.add(
      ChatMessage(
        text: text,
        isUser: true,
        timestamp: DateTime.now(),
      ),
    );
    _notifyMessagesChanged();
    _isSending.value = true;
    _scrollToBottom();

    // 1. Cek apakah butuh konfirmasi multi-nominal
    final multiCheck = ChatNominalParser.checkMultiNominal(text);
    if (multiCheck != null) {
      await Future<void>.delayed(const Duration(milliseconds: 450));
      if (!mounted) return;
      _messages.add(
        ChatMessage(
          text:
              'Ada dua angka di pesanmu (${multiCheck['qty']} dan ${formatRupiahTx(multiCheck['rec_amount']).replaceAll('Rp ', '')}). Nominal total mana yang ingin dicatat?',
          isUser: false,
          timestamp: DateTime.now(),
          confirmationData: multiCheck,
        ),
      );
      _notifyMessagesChanged();
      _isSending.value = false;
      _scrollToBottom();
      return;
    }

    // 2. Kirim pesan ke backend NLP
    await _sendToBackend(text);
  }

  Future<void> _sendToBackend(String text) async {
    _sendingStatusText.value = 'Bot sedang memproses transaksi...';
    if (!_isSending.value) {
      _isSending.value = true;
    }

    try {
      final res = await ApiService.sendChatMessage(text);
      final message =
          res['message']?.toString() ?? 'Transaksi berhasil dicatat!';
      final data = res['data'] is Map<String, dynamic>
          ? res['data'] as Map<String, dynamic>
          : null;

      if (data != null &&
          NotificationService.isTodayDateString(data['date']?.toString())) {
        NotificationService.syncDailyTransactionReminder(
          hasTransactionToday: true,
        );
        NotificationService.refreshUnreadBadge();
      }

      if (!mounted) return;
      _messages.add(
        ChatMessage(
          text: message,
          isUser: false,
          timestamp: DateTime.now(),
          transactionData: data,
        ),
      );
      _notifyMessagesChanged();
    } catch (e) {
      if (!mounted) return;
      final errorMsg = e.toString().replaceFirst('Exception: ', '');
      _messages.add(
        ChatMessage(
          text:
              '$errorMsg\n\nTips: Pastikan menyertakan angka/nominal, contoh: "Kopi 20k" atau "Makan siang 15000"',
          isUser: false,
          timestamp: DateTime.now(),
          isError: true,
        ),
      );
      _notifyMessagesChanged();
    } finally {
      if (mounted) {
        _isSending.value = false;
        _scrollToBottom();
      }
    }
  }

  Future<void> _cancelTransaction(ChatMessage msg) async {
    final txId = msg.transactionData?['id'];
    if (txId == null) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Batalkan Transaksi?'),
        content: const Text(
          'Transaksi yang baru dicatat ini akan dihapus dari catatan keuangan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: const Text('Kembali'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(d, true),
            child: const Text('Batalkan', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;
    try {
      await ApiService.deleteTransaction(txId);
      if (!mounted) return;
      msg.isCancelled = true;
      _notifyMessagesChanged();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Transaksi berhasil dibatalkan.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal membatalkan transaksi: $e')),
      );
    }
  }

  void _openEditTransaction(Map<String, dynamic> data) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AddTransactionPage(transactionToEdit: data),
      ),
    );
  }

  void _handleManualInput(String rawMsg) {
    _textController.text = rawMsg;
    _textController.selection = TextSelection.collapsed(offset: rawMsg.length);
    _inputFocusNode.requestFocus();
  }

  Future<void> _openScanSourceSheet() async {
    if (_isSending.value) return;
    _inputFocusNode.unfocus();

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: isDark ? AppColors.surfaceDark : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => ChatScanSourceSheet(
        isDark: isDark,
        onPickCamera: () => Navigator.pop(sheetCtx, ImageSource.camera),
        onPickGallery: () => Navigator.pop(sheetCtx, ImageSource.gallery),
      ),
    );

    if (source == null || !mounted) return;
    await _pickAndScanReceipt(source);
  }

  Future<void> _pickAndScanReceipt(ImageSource source) async {
    if (_isSending.value) return;

    final bool granted;
    if (source == ImageSource.camera) {
      granted = await PermissionService.requestCameraPermission(context);
    } else {
      granted = await PermissionService.requestPhotosPermission(context);
    }
    if (!granted || !mounted) return;

    final XFile? picked;
    try {
      picked = await _imagePicker.pickImage(
        source: source,
        maxWidth: 960,
        maxHeight: 1280,
        imageQuality: 75,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal membuka gambar: $e'),
          backgroundColor: const Color(0xFFDC2626),
        ),
      );
      return;
    }

    if (picked == null) return;
    if (!mounted) {
      _deleteTempFileSilently(picked.path);
      return;
    }
    _tempReceiptPaths.add(picked.path);

    // Pastikan daftar dompet & kategori siap untuk kartu pratinjau
    if (_activeWallets.value.isEmpty || _expenseCategories.value.isEmpty) {
      await _loadDraftReferenceData();
      if (!mounted) return;
    }

    _messages.add(
      ChatMessage(
        text: source == ImageSource.camera
            ? 'Scan Struk Belanja'
            : 'Scan Struk / Screenshot M-Banking',
        isUser: true,
        timestamp: DateTime.now(),
        imagePath: picked.path,
      ),
    );
    _notifyMessagesChanged();
    _sendingStatusText.value = 'Memindai struk & membaca teks OCR...';
    _isSending.value = true;
    _scrollToBottom();

    try {
      final res = await ApiService.scanReceipt(File(picked.path));
      final message = res['message']?.toString() ??
          'Struk berhasil dipindai. Periksa detail sebelum menyimpan.';
      final data = res['data'] is Map<String, dynamic>
          ? Map<String, dynamic>.from(res['data'] as Map<String, dynamic>)
          : null;

      if (!mounted) return;
      if (data == null) {
        throw Exception(
          'Hasil pindai tidak terbaca. Coba foto ulang atau ketik manual.',
        );
      }

      _messages.add(
        ChatMessage(
          text: message,
          isUser: false,
          timestamp: DateTime.now(),
          draftData: data,
        ),
      );
      _notifyMessagesChanged();
    } catch (e) {
      if (!mounted) return;
      final errorMsg = e.toString().replaceFirst('Exception: ', '').trim();
      _messages.add(
        ChatMessage(
          text:
              '$errorMsg\n\nTips: Pastikan tulisan total di struk/screenshot terlihat jelas dan tidak terpotong, atau ketik transaksi secara manual.',
          isUser: false,
          timestamp: DateTime.now(),
          isError: true,
        ),
      );
      _notifyMessagesChanged();
    } finally {
      if (mounted) {
        _isSending.value = false;
        _sendingStatusText.value = 'Bot sedang memproses transaksi...';
        _scrollToBottom();
      }
    }
  }

  Future<bool> _saveReceiptDraft(
    ChatMessage draftMsg,
    ReceiptDraftPayload payload,
  ) async {
    try {
      final res = await ApiService.createTransaction(
        type: payload.type,
        amount: payload.amount,
        description: payload.description,
        categoryId: payload.categoryId,
        source: payload.walletType ?? 'cash',
        walletId: payload.walletId,
        date: payload.date,
      );

      if (!mounted) return false;

      final rawData = res['data'] is Map
          ? Map<String, dynamic>.from(res['data'] as Map)
          : <String, dynamic>{};

      if (NotificationService.isTodayDateString(
        rawData['date']?.toString() ?? payload.date,
      )) {
        NotificationService.syncDailyTransactionReminder(
          hasTransactionToday: true,
        );
        NotificationService.refreshUnreadBadge();
      }

      final savedWalletName =
          rawData['wallet_name']?.toString() ?? payload.walletName ?? 'Dompet';
      final enrichedTxData = <String, dynamic>{
        ...rawData,
        'type': payload.type,
        'amount': payload.amount,
        'description': payload.description,
        'category': payload.categoryName,
        'category_id': payload.categoryId,
        'wallet_id': rawData['wallet_id'] ?? payload.walletId,
        'wallet_name': savedWalletName,
        'source': payload.walletType ?? 'cash',
        'source_label': savedWalletName,
        'date': rawData['date'] ?? payload.date,
      };

      draftMsg.isDraftSaved = true;
      _messages.add(
        ChatMessage(
          text: res['message']?.toString() ?? 'Transaksi berhasil disimpan!',
          isUser: false,
          timestamp: DateTime.now(),
          transactionData: enrichedTxData,
        ),
      );
      _notifyMessagesChanged();
      _scrollToBottom();
      return true;
    } catch (e) {
      if (!mounted) return false;
      final errorMsg = e.toString().replaceFirst('Exception: ', '').trim();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal menyimpan transaksi: $errorMsg'),
          backgroundColor: const Color(0xFFDC2626),
        ),
      );
      return false;
    }
  }

  void _discardReceiptDraft(ChatMessage draftMsg) {
    if (draftMsg.isDraftSaved || draftMsg.isDraftDiscarded) return;
    draftMsg.isDraftDiscarded = true;
    _notifyMessagesChanged();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? AppColors.surfaceDark : Colors.white;
    final textColor =
        isDark ? AppColors.textDarkPrimary : AppColors.textPrimary;
    final subTextColor =
        isDark ? AppColors.textDarkSecondary : AppColors.textSecondary;

    return Scaffold(
      backgroundColor: isDark ? AppColors.bgDark : const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: cardBg,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        leading: Padding(
          padding: const EdgeInsets.only(left: 14, top: 8, bottom: 8),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => Navigator.pop(context, true),
            child: Container(
              decoration: BoxDecoration(
                color: isDark
                    ? AppColors.surfaceDarkHigh
                    : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.arrow_back_ios_new_rounded,
                size: 16,
                color: textColor,
              ),
            ),
          ),
        ),
        title: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: _primaryBrand,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Center(
                child: Icon(
                  Icons.smart_toy_rounded,
                  color: Colors.white,
                  size: 20,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'FinChat Assistant',
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: textColor,
                  ),
                ),
                const Row(
                  children: [
                    CircleAvatar(
                      radius: 3.5,
                      backgroundColor: Color(0xFF10B981),
                    ),
                    SizedBox(width: 5),
                    Text(
                      'Bot Parser Siap',
                      style: TextStyle(
                        fontSize: 11,
                        color: Color(0xFF10B981),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 14, bottom: 6),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF1E293B)
                      : const Color(0xFFEEF2FF),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  ChatNominalParser.formatDateHeader(DateTime.now()),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: isDark
                        ? const Color(0xFFA5B4FC)
                        : const Color(0xFF4F46E5),
                  ),
                ),
              ),
            ),
            Expanded(
              child: ValueListenableBuilder<int>(
                valueListenable: _messagesVersion,
                builder: (context, _, __) {
                  return ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    itemCount: _messages.length,
                    itemBuilder: (context, index) {
                      final msg = _messages[index];
                      if (msg.isUser) {
                        return ChatUserBubble(message: msg, isDark: isDark);
                      }

                      final isFirstWelcome = index == 0;
                      return _BotMessageRow(
                        message: msg,
                        subTextColor: subTextColor,
                        content: _buildBotMessageContent(
                          msg: msg,
                          isDark: isDark,
                          isFirstWelcome: isFirstWelcome,
                        ),
                      );
                    },
                  );
                },
              ),
            ),
            ChatTypingIndicator(
              isSendingListenable: _isSending,
              statusTextListenable: _sendingStatusText,
              isDark: isDark,
            ),
            ChatInputBar(
              controller: _textController,
              focusNode: _inputFocusNode,
              isSendingListenable: _isSending,
              hasTextListenable: _hasInputText,
              isDark: isDark,
              onSend: _sendMessage,
              onScanReceipt: _openScanSourceSheet,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBotMessageContent({
    required ChatMessage msg,
    required bool isDark,
    required bool isFirstWelcome,
  }) {
    if (isFirstWelcome) {
      return ChatWelcomeBubble(
        userNameListenable: _userName,
        isDark: isDark,
        onSelectQuickTemplate: _sendMessage,
      );
    }

    if (msg.draftData != null) {
      return ChatReceiptDraftCard(
        key: ObjectKey(msg),
        message: msg,
        isDark: isDark,
        walletsListenable: _activeWallets,
        expenseCategoriesListenable: _expenseCategories,
        incomeCategoriesListenable: _incomeCategories,
        onSaveDraft: (payload) => _saveReceiptDraft(msg, payload),
        onDiscardDraft: () => _discardReceiptDraft(msg),
      );
    }

    if (msg.transactionData != null) {
      return ChatTransactionCard(
        message: msg,
        isDark: isDark,
        onEdit: () => _openEditTransaction(msg.transactionData!),
        onCancel: () => _cancelTransaction(msg),
      );
    }

    if (msg.confirmationData != null) {
      return ChatConfirmationCard(
        message: msg,
        isDark: isDark,
        onSelectOption: _sendToBackend,
        onManualInput: _handleManualInput,
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: isDark ? AppColors.surfaceDark : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: msg.isError
              ? const Color(0xFFFCA5A5)
              : (isDark ? AppColors.borderDark : AppColors.borderLight),
        ),
      ),
      child: Text(
        msg.text,
        style: TextStyle(
          color: msg.isError
              ? const Color(0xFFDC2626)
              : (isDark ? Colors.white : AppColors.textPrimary),
          fontSize: 13.5,
          height: 1.4,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}

class _BotMessageRow extends StatelessWidget {
  static const Color _primaryBrand = Color(0xFF5B4DFF);

  final ChatMessage message;
  final Color subTextColor;
  final Widget content;

  const _BotMessageRow({
    required this.message,
    required this.subTextColor,
    required this.content,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            margin: const EdgeInsets.only(top: 2),
            decoration: const BoxDecoration(
              color: _primaryBrand,
              shape: BoxShape.circle,
            ),
            child: const Center(
              child: Icon(
                Icons.smart_toy_rounded,
                color: Colors.white,
                size: 18,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                content,
                const SizedBox(height: 4),
                Text(
                  ChatNominalParser.formatTime(message.timestamp),
                  style: TextStyle(fontSize: 10.5, color: subTextColor),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
