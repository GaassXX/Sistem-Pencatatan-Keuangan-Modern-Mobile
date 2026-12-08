import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../constants/app_colors.dart';

class ChatTypingIndicator extends StatelessWidget {
  final ValueListenable<bool> isSendingListenable;
  final bool isDark;

  const ChatTypingIndicator({
    super.key,
    required this.isSendingListenable,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final subTextColor =
        isDark ? AppColors.textDarkSecondary : AppColors.textSecondary;

    return ValueListenableBuilder<bool>(
      valueListenable: isSendingListenable,
      builder: (_, isSending, __) {
        if (!isSending) return const SizedBox.shrink();
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          alignment: Alignment.centerLeft,
          child: Row(
            children: [
              const SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Color(0xFF5B4DFF),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                'Bot sedang memproses transaksi...',
                style: TextStyle(
                  fontSize: 12,
                  fontStyle: FontStyle.italic,
                  color: subTextColor,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class ChatInputBar extends StatelessWidget {
  static const Color _primaryBrand = Color(0xFF5B4DFF);

  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueListenable<bool> isSendingListenable;
  final ValueListenable<bool> hasTextListenable;
  final bool isDark;
  final VoidCallback onSend;

  const ChatInputBar({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.isSendingListenable,
    required this.hasTextListenable,
    required this.isDark,
    required this.onSend,
  });

  @override
  Widget build(BuildContext context) {
    final cardBg = isDark ? AppColors.surfaceDark : Colors.white;
    final textColor =
        isDark ? AppColors.textDarkPrimary : AppColors.textPrimary;
    final subTextColor =
        isDark ? AppColors.textDarkSecondary : AppColors.textSecondary;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: cardBg,
        border: Border(
          top: BorderSide(
            color: isDark ? AppColors.borderDark : AppColors.borderLight,
            width: 1,
          ),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: isDark ? AppColors.bgDark : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(24),
              ),
              child: TextField(
                controller: controller,
                focusNode: focusNode,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => onSend(),
                style: TextStyle(color: textColor, fontSize: 14),
                decoration: InputDecoration(
                  hintText: 'Tulis transaksi, misal: Kopi 20k...',
                  hintStyle: TextStyle(color: subTextColor, fontSize: 13),
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          ListenableBuilder(
            listenable: Listenable.merge([
              isSendingListenable,
              hasTextListenable,
            ]),
            builder: (_, __) {
              final canSend =
                  !isSendingListenable.value && hasTextListenable.value;
              return Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color:
                      canSend ? _primaryBrand : _primaryBrand.withOpacity(0.45),
                  shape: BoxShape.circle,
                ),
                child: IconButton(
                  icon: const Icon(
                    Icons.arrow_upward_rounded,
                    color: Colors.white,
                    size: 20,
                  ),
                  onPressed: canSend ? onSend : null,
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
