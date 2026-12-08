import 'package:flutter/material.dart';

import '../../constants/app_colors.dart';
import '../../models/wallet.dart';
import '../../services/api_service.dart';
import '../../utils/format_helper.dart';

class WalletMutationsSheet extends StatefulWidget {
  final Wallet wallet;

  const WalletMutationsSheet({
    super.key,
    required this.wallet,
  });

  @override
  State<WalletMutationsSheet> createState() => _WalletMutationsSheetState();
}

class _WalletMutationsSheetState extends State<WalletMutationsSheet> {
  static const List<String> _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];

  bool _loading = true;
  String? _error;
  List<dynamic> _transactions = [];

  @override
  void initState() {
    super.initState();
    _loadMutations();
  }

  Future<void> _loadMutations() async {
    try {
      final data = await ApiService.getWalletTransactions(widget.wallet.id);
      if (!mounted) return;
      setState(() {
        _transactions = (data['transactions'] as List?) ?? [];
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  String _formatMutationDateTime(dynamic createdAt, dynamic date) {
    if (createdAt != null && createdAt.toString().trim().isNotEmpty) {
      String s = createdAt.toString().trim();
      if (!s.endsWith('Z') &&
          !s.contains('+') &&
          !RegExp(r'-\d{2}:\d{2}$').hasMatch(s)) {
        s += 'Z';
      }
      final dt = DateTime.tryParse(s)?.toLocal();
      if (dt != null) {
        final now = DateTime.now();
        final today = DateTime(now.year, now.month, now.day);
        final itemDate = DateTime(dt.year, dt.month, dt.day);
        final timeStr =
            '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';

        if (today == itemDate) {
          return 'Hari ini, $timeStr';
        }
        if (today.difference(itemDate).inDays == 1) {
          return 'Kemarin, $timeStr';
        }
        return '${dt.day} ${_months[dt.month - 1]} ${dt.year}, $timeStr';
      }
    }

    if (date != null && date.toString().trim().isNotEmpty) {
      String raw = date.toString().trim();
      if (raw.contains('T')) {
        raw = raw.split('T').first;
      }
      final dt = DateTime.tryParse(raw);
      if (dt != null) {
        return '${dt.day} ${_months[dt.month - 1]} ${dt.year}';
      }
    }

    return '-';
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDarkMode ? AppColors.surfaceDark : Colors.white;
    final borderColor =
        isDarkMode ? AppColors.borderDark : const Color(0xFFE2E8F0);
    final textColor =
        isDarkMode ? AppColors.textDarkPrimary : const Color(0xFF1E293B);
    final subtextColor =
        isDarkMode ? AppColors.textDarkSecondary : const Color(0xFF64748B);

    return Container(
      height: MediaQuery.of(context).size.height * 0.78,
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 44,
              height: 5,
              decoration: BoxDecoration(
                color: isDarkMode ? AppColors.borderDark : Colors.grey.shade300,
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Mutasi: ${widget.wallet.name}',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: textColor,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: widget.wallet.parsedColor.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'Saldo Saat Ini: ${formatRupiah(widget.wallet.currentBalance)}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: widget.wallet.parsedColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: Icon(Icons.close_rounded, color: textColor),
                style: IconButton.styleFrom(
                  backgroundColor: isDarkMode
                      ? AppColors.surfaceDarkHigh
                      : Colors.grey.shade100,
                ),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Divider(color: borderColor, height: 1),
          const SizedBox(height: 12),
          if (_loading)
            const Expanded(child: Center(child: CircularProgressIndicator()))
          else if (_error != null)
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    'Gagal memuat mutasi: $_error',
                    style: const TextStyle(color: Colors.red),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            )
          else if (_transactions.isEmpty)
            Expanded(
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 70,
                      height: 70,
                      decoration: BoxDecoration(
                        color: isDarkMode
                            ? AppColors.surfaceDarkHigh
                            : Colors.grey.shade100,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.receipt_long_outlined,
                        size: 36,
                        color: subtextColor,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Belum Ada Mutasi',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: textColor,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Semua transaksi dari dompet ini akan tercatat di sini',
                      style: TextStyle(fontSize: 12, color: subtextColor),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            )
          else
            Expanded(
              child: ListView.separated(
                itemCount: _transactions.length,
                physics: const BouncingScrollPhysics(),
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (_, idx) {
                  final tx = _transactions[idx];
                  final type = tx['type']?.toString() ?? '';
                  final isIncome = type == 'income' || type == 'transfer_in';
                  final amt = (tx['amount'] is num)
                      ? (tx['amount'] as num).toDouble()
                      : 0.0;
                  final formattedDate =
                      _formatMutationDateTime(tx['created_at'], tx['date']);

                  IconData icon = Icons.arrow_upward_rounded;
                  Color color = const Color(0xFFEF4444);

                  if (type == 'income') {
                    icon = Icons.arrow_downward_rounded;
                    color = const Color(0xFF10B981);
                  } else if (type == 'transfer_in') {
                    icon = Icons.swap_horiz_rounded;
                    color = const Color(0xFF3B82F6);
                  } else if (type == 'transfer_out') {
                    icon = Icons.swap_horiz_rounded;
                    color = const Color(0xFFF59E0B);
                  }

                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: isDarkMode
                          ? AppColors.surfaceDarkHigh
                          : const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isDarkMode
                            ? AppColors.borderDark
                            : const Color(0xFFE2E8F0),
                        width: 0.8,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: color.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(icon, color: color, size: 20),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                tx['description']?.toString() ?? '-',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: textColor,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isDarkMode
                                          ? Colors.black26
                                          : const Color(0xFFE2E8F0),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      tx['category']?.toString() ?? '-',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w600,
                                        color: subtextColor,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    formattedDate,
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: subtextColor,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${isIncome ? '+' : '-'}${formatRupiah(amt)}',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: isIncome
                                ? const Color(0xFF10B981)
                                : const Color(0xFFEF4444),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}
