import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../utils/format_helper.dart';

class WalletTotalBalanceCard extends StatelessWidget {
  final double totalBalance;
  final ValueListenable<bool> hideBalanceListenable;
  final VoidCallback onToggleHideBalance;
  final VoidCallback onTransfer;
  final VoidCallback onAddWallet;

  const WalletTotalBalanceCard({
    super.key,
    required this.totalBalance,
    required this.hideBalanceListenable,
    required this.onToggleHideBalance,
    required this.onTransfer,
    required this.onAddWallet,
  });

  @override
  Widget build(BuildContext context) {
    // Tanpa blur shadow berat agar scroll SliverList tetap mulus pada Android < 10.
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF1E1B4B), Color(0xFF312E81), Color(0xFF4338CA)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ValueListenableBuilder<bool>(
            valueListenable: hideBalanceListenable,
            builder: (_, hideBalance, __) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'TOTAL SALDO AKTIF',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.2,
                          color: Colors.white70,
                        ),
                      ),
                      GestureDetector(
                        onTap: onToggleHideBalance,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                hideBalance
                                    ? Icons.visibility_rounded
                                    : Icons.visibility_off_rounded,
                                size: 13,
                                color: Colors.white,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                hideBalance ? 'Tampilkan' : 'Sembunyikan',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    hideBalance ? '••••••••' : formatRupiah(totalBalance),
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                      letterSpacing: -0.5,
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          const Divider(color: Colors.white24, height: 1),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white.withOpacity(0.2),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                  icon: const Icon(
                    Icons.compare_arrows_rounded,
                    color: Colors.white,
                    size: 18,
                  ),
                  label: const Text(
                    'Transfer Dana',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  onPressed: onTransfer,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                  icon: const Icon(
                    Icons.add_rounded,
                    color: Color(0xFF4338CA),
                    size: 18,
                  ),
                  label: const Text(
                    'Tambah Dompet',
                    style: TextStyle(
                      color: Color(0xFF4338CA),
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  onPressed: onAddWallet,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
