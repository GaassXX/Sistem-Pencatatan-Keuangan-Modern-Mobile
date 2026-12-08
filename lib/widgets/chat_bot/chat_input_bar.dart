import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../constants/app_colors.dart';

class ChatTypingIndicator extends StatelessWidget {
  final ValueListenable<bool> isSendingListenable;
  final ValueListenable<String>? statusTextListenable;
  final bool isDark;

  const ChatTypingIndicator({
    super.key,
    required this.isSendingListenable,
    this.statusTextListenable,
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
              if (statusTextListenable != null)
                ValueListenableBuilder<String>(
                  valueListenable: statusTextListenable!,
                  builder: (_, statusText, __) {
                    return Text(
                      statusText,
                      style: TextStyle(
                        fontSize: 12,
                        fontStyle: FontStyle.italic,
                        color: subTextColor,
                      ),
                    );
                  },
                )
              else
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
  final VoidCallback? onScanReceipt;

  const ChatInputBar({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.isSendingListenable,
    required this.hasTextListenable,
    required this.isDark,
    required this.onSend,
    this.onScanReceipt,
  });

  @override
  Widget build(BuildContext context) {
    final cardBg = isDark ? AppColors.surfaceDark : Colors.white;
    final textColor =
        isDark ? AppColors.textDarkPrimary : AppColors.textPrimary;
    final subTextColor =
        isDark ? AppColors.textDarkSecondary : AppColors.textSecondary;
    final inputFillColor = isDark ? AppColors.bgDark : const Color(0xFFF1F5F9);
    final idleBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(24),
      borderSide: BorderSide(
        color: isDark ? AppColors.borderDark : const Color(0xFFE2E8F0),
        width: 1,
      ),
    );
    final focusedBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(24),
      borderSide: const BorderSide(
        color: _primaryBrand,
        width: 1.5,
      ),
    );

    return Container(
      decoration: BoxDecoration(
        color: cardBg,
        border: Border(
          top: BorderSide(
            color: isDark ? AppColors.borderDark : AppColors.borderLight,
            width: 1,
          ),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
          if (onScanReceipt != null) ...[
            ValueListenableBuilder<bool>(
              valueListenable: isSendingListenable,
              builder: (_, isSending, __) {
                return Tooltip(
                  message: 'Scan Struk / Screenshot M-Banking',
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: isDark
                          ? AppColors.surfaceDarkHigh
                          : const Color(0xFFEEF2FF),
                      shape: BoxShape.circle,
                    ),
                    child: IconButton(
                      icon: Icon(
                        Icons.document_scanner_outlined,
                        color: isSending
                            ? subTextColor
                            : (isDark
                                ? const Color(0xFFA5B4FC)
                                : _primaryBrand),
                        size: 20,
                      ),
                      onPressed: isSending ? null : onScanReceipt,
                    ),
                  ),
                );
              },
            ),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: TextField(
              controller: controller,
              focusNode: focusNode,
              minLines: 1,
              maxLines: 4,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => onSend(),
              style: TextStyle(color: textColor, fontSize: 14),
              decoration: InputDecoration(
                hintText: 'Catat cepat, mis. Kopi 20k',
                hintStyle: TextStyle(color: subTextColor, fontSize: 13),
                filled: true,
                fillColor: inputFillColor,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                border: idleBorder,
                enabledBorder: idleBorder,
                disabledBorder: idleBorder,
                focusedBorder: focusedBorder,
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
        ),
      ),
    );
  }
}
