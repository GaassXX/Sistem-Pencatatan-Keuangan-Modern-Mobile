import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../constants/app_colors.dart';
import '../../models/chat_message.dart';
import '../../utils/category_helper.dart';

class ReceiptDraftPayload {
  final String type;
  final double amount;
  final String description;
  final int categoryId;
  final String categoryName;
  final int? walletId;
  final String? walletName;
  final String? walletType;
  final String date;

  const ReceiptDraftPayload({
    required this.type,
    required this.amount,
    required this.description,
    required this.categoryId,
    required this.categoryName,
    required this.walletId,
    required this.walletName,
    required this.walletType,
    required this.date,
  });
}

typedef ReceiptDraftSaveCallback = Future<bool> Function(
  ReceiptDraftPayload payload,
);

class ChatReceiptDraftCard extends StatefulWidget {
  final ChatMessage message;
  final bool isDark;
  final ValueListenable<List<Map<String, dynamic>>> walletsListenable;
  final ValueListenable<List<Map<String, dynamic>>> expenseCategoriesListenable;
  final ValueListenable<List<Map<String, dynamic>>> incomeCategoriesListenable;
  final ReceiptDraftSaveCallback onSaveDraft;
  final VoidCallback onDiscardDraft;

  const ChatReceiptDraftCard({
    super.key,
    required this.message,
    required this.isDark,
    required this.walletsListenable,
    required this.expenseCategoriesListenable,
    required this.incomeCategoriesListenable,
    required this.onSaveDraft,
    required this.onDiscardDraft,
  });

  @override
  State<ChatReceiptDraftCard> createState() => _ChatReceiptDraftCardState();
}

class _ChatReceiptDraftCardState extends State<ChatReceiptDraftCard> {
  static const Color _primaryBrand = Color(0xFF5B4DFF);

  late final TextEditingController _amountController;
  late final TextEditingController _descriptionController;
  late final ValueNotifier<String> _selectedType;
  late final ValueNotifier<int?> _selectedCategoryId;
  late final ValueNotifier<int?> _selectedWalletId;
  late final ValueNotifier<bool> _isSaving;
  late final ValueNotifier<String?> _validationError;

  bool _walletAutoDetected = false;

  @override
  void initState() {
    super.initState();
    final draft = widget.message.draftData ?? const <String, dynamic>{};

    final rawAmount = amountValue(draft['amount']);
    final amountText = rawAmount > 0 ? rawAmount.round().toString() : '';
    final descriptionText = draft['description']?.toString() ?? '';
    final initialType =
        draft['type']?.toString() == 'income' ? 'income' : 'expense';
    final initialCategoryId = _toInt(draft['category_id']);
    final suggestedWalletId = _toInt(draft['suggested_wallet_id']);

    _walletAutoDetected = suggestedWalletId != null;

    _amountController = TextEditingController(text: amountText);
    _descriptionController = TextEditingController(text: descriptionText);
    _selectedType = ValueNotifier<String>(initialType);
    _selectedCategoryId = ValueNotifier<int?>(initialCategoryId);
    _selectedWalletId = ValueNotifier<int?>(suggestedWalletId);
    _isSaving = ValueNotifier<bool>(false);
    _validationError = ValueNotifier<String?>(null);
  }

  @override
  void dispose() {
    _amountController.dispose();
    _descriptionController.dispose();
    _selectedType.dispose();
    _selectedCategoryId.dispose();
    _selectedWalletId.dispose();
    _isSaving.dispose();
    _validationError.dispose();
    super.dispose();
  }

  int? _toInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value == null) return null;
    return int.tryParse(value.toString());
  }

  List<Map<String, dynamic>> _currentCategories(String type) {
    return type == 'income'
        ? widget.incomeCategoriesListenable.value
        : widget.expenseCategoriesListenable.value;
  }

  int? _resolveValidCategoryId(
    String type,
    int? preferredId,
    List<Map<String, dynamic>> categories,
  ) {
    if (categories.isEmpty) return preferredId;
    if (preferredId != null &&
        categories.any((c) => _toInt(c['id']) == preferredId)) {
      return preferredId;
    }
    return _toInt(categories.first['id']);
  }

  void _onTypeChanged(String newType) {
    if (_isSaving.value || _selectedType.value == newType) return;
    _selectedType.value = newType;
    final cats = _currentCategories(newType);
    _selectedCategoryId.value =
        cats.isNotEmpty ? _toInt(cats.first['id']) : null;
    _validationError.value = null;
  }

  Future<void> _handleSave() async {
    if (_isSaving.value ||
        widget.message.isDraftSaved ||
        widget.message.isDraftDiscarded) {
      return;
    }

    final cleanDigits =
        _amountController.text.replaceAll(RegExp(r'[^0-9]'), '');
    final parsedAmount = double.tryParse(cleanDigits) ?? 0;
    if (parsedAmount <= 0) {
      _validationError.value = 'Nominal harus lebih dari Rp 0.';
      return;
    }

    final description = _descriptionController.text.trim();
    if (description.isEmpty) {
      _validationError.value = 'Nama merchant / deskripsi tidak boleh kosong.';
      return;
    }

    final txType = _selectedType.value;
    final categories = _currentCategories(txType);
    final categoryId =
        _resolveValidCategoryId(txType, _selectedCategoryId.value, categories);
    if (categoryId == null) {
      _validationError.value = 'Kategori belum tersedia. Coba muat ulang.';
      return;
    }

    final wallets = widget.walletsListenable.value;
    int? chosenWalletId = _selectedWalletId.value;
    Map<String, dynamic>? chosenWallet;
    if (chosenWalletId != null) {
      for (final w in wallets) {
        if (_toInt(w['id']) == chosenWalletId) {
          chosenWallet = w;
          break;
        }
      }
      if (chosenWallet == null) {
        chosenWalletId = null;
      }
    }

    if (wallets.isNotEmpty && chosenWalletId == null) {
      _validationError.value = 'Pilih sumber dompet terlebih dahulu.';
      return;
    }

    String categoryName =
        widget.message.draftData?['category']?.toString() ?? 'Lain-lain';
    for (final c in categories) {
      if (_toInt(c['id']) == categoryId) {
        categoryName = c['name']?.toString() ?? categoryName;
        break;
      }
    }

    final draftDate = widget.message.draftData?['date']?.toString() ??
        DateTime.now().toIso8601String().split('T').first;

    _validationError.value = null;
    _isSaving.value = true;

    try {
      final saved = await widget.onSaveDraft(
        ReceiptDraftPayload(
          type: txType,
          amount: parsedAmount,
          description: description,
          categoryId: categoryId,
          categoryName: categoryName,
          walletId: chosenWalletId,
          walletName: chosenWallet?['name']?.toString(),
          walletType: chosenWallet?['type']?.toString(),
          date: draftDate,
        ),
      );
      if (!saved && mounted) {
        _isSaving.value = false;
      }
    } catch (_) {
      if (mounted) {
        _isSaving.value = false;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDark;
    final isSaved = widget.message.isDraftSaved;
    final isDiscarded = widget.message.isDraftDiscarded;
    final isLocked = isSaved || isDiscarded;

    final primaryText =
        isDark ? AppColors.textDarkPrimary : AppColors.textPrimary;
    final secondaryText =
        isDark ? AppColors.textDarkSecondary : AppColors.textSecondary;
    final fieldBg = isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
    final borderColor = isDark ? AppColors.borderDark : AppColors.borderLight;
    final detectedHint =
        widget.message.draftData?['detected_payment_hint']?.toString();

    return RepaintBoundary(
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: isDark ? AppColors.surfaceDark : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSaved
                ? const Color(0xFF10B981).withOpacity(0.5)
                : isDiscarded
                    ? Colors.grey.withOpacity(0.4)
                    : borderColor,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(isSaved: isSaved, isDiscarded: isDiscarded),
            const SizedBox(height: 12),
            if (isLocked)
              _buildLockedSummary(
                isSaved: isSaved,
                primaryText: primaryText,
                secondaryText: secondaryText,
                fieldBg: fieldBg,
              )
            else ...[
              _buildTypeToggle(
                fieldBg: fieldBg,
                borderColor: borderColor,
                secondaryText: secondaryText,
              ),
              const SizedBox(height: 10),
              _buildFieldLabel('Nominal (Rp)', secondaryText),
              const SizedBox(height: 4),
              _buildTextField(
                controller: _amountController,
                hint: 'Contoh: 45000',
                prefixText: 'Rp ',
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                primaryText: primaryText,
                secondaryText: secondaryText,
                fieldBg: fieldBg,
                borderColor: borderColor,
              ),
              const SizedBox(height: 10),
              _buildFieldLabel('Merchant / Deskripsi', secondaryText),
              const SizedBox(height: 4),
              _buildTextField(
                controller: _descriptionController,
                hint: 'Nama toko atau penerima',
                primaryText: primaryText,
                secondaryText: secondaryText,
                fieldBg: fieldBg,
                borderColor: borderColor,
              ),
              const SizedBox(height: 10),
              _buildFieldLabel('Kategori', secondaryText),
              const SizedBox(height: 4),
              _buildCategoryDropdown(
                isDark: isDark,
                primaryText: primaryText,
                secondaryText: secondaryText,
                fieldBg: fieldBg,
                borderColor: borderColor,
              ),
              const SizedBox(height: 12),
              _buildWalletSection(
                isDark: isDark,
                primaryText: primaryText,
                secondaryText: secondaryText,
                borderColor: borderColor,
                detectedHint: detectedHint,
              ),
              ValueListenableBuilder<String?>(
                valueListenable: _validationError,
                builder: (_, err, __) {
                  if (err == null || err.isEmpty) {
                    return const SizedBox.shrink();
                  }
                  return Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(
                      err,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFFDC2626),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 14),
              _buildActionButtons(isDark: isDark, borderColor: borderColor),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildHeader({required bool isSaved, required bool isDiscarded}) {
    final Color badgeBg;
    final Color badgeColor;
    final IconData badgeIcon;
    final String badgeText;

    if (isSaved) {
      badgeBg = const Color(0xFFD1FAE5);
      badgeColor = const Color(0xFF047857);
      badgeIcon = Icons.check_circle_outline_rounded;
      badgeText = 'Draft Tersimpan';
    } else if (isDiscarded) {
      badgeBg = Colors.grey.shade200;
      badgeColor = Colors.grey.shade700;
      badgeIcon = Icons.cancel_outlined;
      badgeText = 'Draft Dibatalkan';
    } else {
      badgeBg = const Color(0xFFEEF2FF);
      badgeColor = _primaryBrand;
      badgeIcon = Icons.document_scanner_rounded;
      badgeText = 'Pratinjau Hasil Scan';
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: badgeBg,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(badgeIcon, size: 13, color: badgeColor),
              const SizedBox(width: 5),
              Text(
                badgeText,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: badgeColor,
                ),
              ),
            ],
          ),
        ),
        const Text(
          'OCR Struk',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: Color(0xFF94A3B8),
          ),
        ),
      ],
    );
  }

  Widget _buildLockedSummary({
    required bool isSaved,
    required Color primaryText,
    required Color secondaryText,
    required Color fieldBg,
  }) {
    final cleanDigits =
        _amountController.text.replaceAll(RegExp(r'[^0-9]'), '');
    final nominal = double.tryParse(cleanDigits) ?? 0;
    final desc = _descriptionController.text.trim();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: fieldBg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  desc.isNotEmpty ? desc : 'Transaksi Scan',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: primaryText,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  isSaved
                      ? 'Sudah disimpan ke catatan transaksi'
                      : 'Dibatalkan sebelum disimpan',
                  style: TextStyle(fontSize: 11, color: secondaryText),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            formatRupiahTx(nominal),
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: isSaved ? const Color(0xFF059669) : secondaryText,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTypeToggle({
    required Color fieldBg,
    required Color borderColor,
    required Color secondaryText,
  }) {
    return ValueListenableBuilder<String>(
      valueListenable: _selectedType,
      builder: (_, type, __) {
        return Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: fieldBg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: borderColor),
          ),
          child: Row(
            children: [
              Expanded(
                child: _TypePill(
                  label: 'Pengeluaran',
                  selected: type == 'expense',
                  selectedColor: const Color(0xFFEF4444),
                  secondaryText: secondaryText,
                  onTap: () => _onTypeChanged('expense'),
                ),
              ),
              Expanded(
                child: _TypePill(
                  label: 'Pemasukan',
                  selected: type == 'income',
                  selectedColor: const Color(0xFF10B981),
                  secondaryText: secondaryText,
                  onTap: () => _onTypeChanged('income'),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildFieldLabel(String label, Color color) {
    return Text(
      label,
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        color: color,
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hint,
    String? prefixText,
    TextInputType? keyboardType,
    List<TextInputFormatter>? inputFormatters,
    required Color primaryText,
    required Color secondaryText,
    required Color fieldBg,
    required Color borderColor,
  }) {
    return ValueListenableBuilder<bool>(
      valueListenable: _isSaving,
      builder: (_, isSaving, __) {
        return TextField(
          controller: controller,
          enabled: !isSaving,
          keyboardType: keyboardType,
          inputFormatters: inputFormatters,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: primaryText,
          ),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.normal,
              color: secondaryText,
            ),
            prefixText: prefixText,
            prefixStyle: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: secondaryText,
            ),
            filled: true,
            fillColor: fieldBg,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 10,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: borderColor),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: borderColor),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: _primaryBrand, width: 1.4),
            ),
          ),
        );
      },
    );
  }

  Widget _buildCategoryDropdown({
    required bool isDark,
    required Color primaryText,
    required Color secondaryText,
    required Color fieldBg,
    required Color borderColor,
  }) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        _selectedType,
        _selectedCategoryId,
        _isSaving,
        widget.expenseCategoriesListenable,
        widget.incomeCategoriesListenable,
      ]),
      builder: (_, __) {
        final categories = _currentCategories(_selectedType.value);
        if (categories.isEmpty) {
          return Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: fieldBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: borderColor),
            ),
            child: Text(
              widget.message.draftData?['category']?.toString() ??
                  'Memuat kategori...',
              style: TextStyle(fontSize: 13, color: secondaryText),
            ),
          );
        }

        final activeId = _resolveValidCategoryId(
          _selectedType.value,
          _selectedCategoryId.value,
          categories,
        );

        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: fieldBg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: borderColor),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<int>(
              value: activeId,
              isExpanded: true,
              dropdownColor: isDark ? AppColors.surfaceDark : Colors.white,
              icon: Icon(
                Icons.keyboard_arrow_down_rounded,
                color: secondaryText,
                size: 20,
              ),
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: primaryText,
              ),
              onChanged: _isSaving.value
                  ? null
                  : (val) {
                      _selectedCategoryId.value = val;
                      _validationError.value = null;
                    },
              items: categories.map((cat) {
                final id = _toInt(cat['id']) ?? 0;
                final name = cat['name']?.toString() ?? 'Lainnya';
                return DropdownMenuItem<int>(
                  value: id,
                  child: Row(
                    children: [
                      Icon(
                        categoryIcon(name),
                        size: 16,
                        color: isDark
                            ? AppColors.accentDark
                            : categoryIconColor(name),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        );
      },
    );
  }

  Widget _buildWalletSection({
    required bool isDark,
    required Color primaryText,
    required Color secondaryText,
    required Color borderColor,
    required String? detectedHint,
  }) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        widget.walletsListenable,
        _selectedWalletId,
        _isSaving,
      ]),
      builder: (_, __) {
        final wallets = widget.walletsListenable.value;
        final selectedId = _selectedWalletId.value;
        final hasSelection = selectedId != null &&
            wallets.any((w) => _toInt(w['id']) == selectedId);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _buildFieldLabel('Sumber Dompet', secondaryText),
                if (hasSelection && _walletAutoDetected)
                  Text(
                    detectedHint != null
                        ? 'Terdeteksi: $detectedHint'
                        : 'Terdeteksi otomatis',
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF10B981),
                    ),
                  )
                else if (!hasSelection)
                  Text(
                    detectedHint != null
                        ? 'Metode: $detectedHint • Pilih dompet'
                        : 'Pilih dompet (1 tap)',
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFFD97706),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            if (wallets.isEmpty)
              Text(
                'Dompet default akan digunakan otomatis.',
                style: TextStyle(fontSize: 11.5, color: secondaryText),
              )
            else
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: wallets.map((w) {
                    final wId = _toInt(w['id']);
                    final wName = w['name']?.toString() ?? 'Dompet';
                    final wType = w['type']?.toString() ?? 'cash';
                    final isSelected = wId != null && wId == selectedId;

                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        avatar: Icon(
                          _walletIcon(wType),
                          size: 15,
                          color: isSelected ? Colors.white : secondaryText,
                        ),
                        label: Text(
                          wName,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: isSelected ? Colors.white : primaryText,
                          ),
                        ),
                        selected: isSelected,
                        showCheckmark: false,
                        selectedColor: _primaryBrand,
                        backgroundColor: isDark
                            ? const Color(0xFF0F172A)
                            : const Color(0xFFF1F5F9),
                        side: BorderSide(
                          color: isSelected ? _primaryBrand : borderColor,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        onSelected: _isSaving.value
                            ? null
                            : (_) {
                                _selectedWalletId.value = wId;
                                _walletAutoDetected = false;
                                _validationError.value = null;
                              },
                      ),
                    );
                  }).toList(),
                ),
              ),
          ],
        );
      },
    );
  }

  IconData _walletIcon(String type) {
    switch (type.toLowerCase()) {
      case 'bank':
        return Icons.account_balance_rounded;
      case 'emoney':
        return Icons.qr_code_2_rounded;
      case 'cash':
        return Icons.payments_outlined;
      default:
        return Icons.account_balance_wallet_outlined;
    }
  }

  Widget _buildActionButtons({
    required bool isDark,
    required Color borderColor,
  }) {
    return ValueListenableBuilder<bool>(
      valueListenable: _isSaving,
      builder: (_, isSaving, __) {
        return Row(
          children: [
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  backgroundColor: isDark
                      ? const Color(0xFF1E293B)
                      : const Color(0xFFF8FAFC),
                  side: BorderSide(color: borderColor),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                ),
                onPressed: isSaving ? null : widget.onDiscardDraft,
                child: Text(
                  'Batal',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: isDark
                        ? AppColors.textDarkSecondary
                        : AppColors.textSecondary,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _primaryBrand,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: _primaryBrand.withOpacity(0.55),
                  disabledForegroundColor: Colors.white70,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                ),
                onPressed: isSaving ? null : _handleSave,
                icon: isSaving
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.check_rounded, size: 16),
                label: Text(
                  isSaving ? 'Menyimpan...' : 'Simpan',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _TypePill extends StatelessWidget {
  final String label;
  final bool selected;
  final Color selectedColor;
  final Color secondaryText;
  final VoidCallback onTap;

  const _TypePill({
    required this.label,
    required this.selected,
    required this.selectedColor,
    required this.secondaryText,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(9),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 7),
        decoration: BoxDecoration(
          color: selected ? selectedColor : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : secondaryText,
          ),
        ),
      ),
    );
  }
}
