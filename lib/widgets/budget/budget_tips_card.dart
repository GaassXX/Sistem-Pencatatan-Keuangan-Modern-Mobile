import 'package:flutter/material.dart';

import '../../utils/category_helper.dart';

class BudgetTipsCard extends StatelessWidget {
  final List<dynamic> budgets;
  final VoidCallback onAdjustBudget;
  final VoidCallback onDismiss;

  const BudgetTipsCard({
    super.key,
    required this.budgets,
    required this.onAdjustBudget,
    required this.onDismiss,
  });

  Widget _buildTipsContent() {
    dynamic overBudget;
    for (final b in budgets) {
      if (b['is_over_limit'] == true ||
          amountValue(b['spent_amount']) > amountValue(b['limit_amount'])) {
        overBudget = b;
        break;
      }
    }

    if (overBudget != null) {
      final overName = overBudget['category_name']?.toString() ?? 'Kategori';
      final deficit = amountValue(overBudget['spent_amount']) -
          amountValue(overBudget['limit_amount']);

      dynamic safeBudget;
      for (final b in budgets) {
        if (b != overBudget &&
            (amountValue(b['limit_amount']) - amountValue(b['spent_amount'])) >
                50000) {
          safeBudget = b;
          break;
        }
      }

      if (safeBudget != null) {
        final safeName =
            safeBudget['category_name']?.toString() ?? 'Belanja Harian';
        return RichText(
          text: TextSpan(
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              height: 1.4,
            ),
            children: [
              const TextSpan(text: 'Pengeluaran '),
              TextSpan(
                text: overName,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const TextSpan(text: ' melebihi batas '),
              TextSpan(
                text: formatRupiahTx(deficit),
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF86EFAC),
                ),
              ),
              const TextSpan(
                text: '. Pertimbangkan untuk mengalihkan sisa anggaran dari ',
              ),
              TextSpan(
                text: safeName,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  decoration: TextDecoration.underline,
                ),
              ),
              const TextSpan(text: '.'),
            ],
          ),
        );
      }

      return RichText(
        text: TextSpan(
          style: const TextStyle(
            color: Colors.white,
            fontSize: 13,
            height: 1.4,
          ),
          children: [
            const TextSpan(text: 'Pengeluaran '),
            TextSpan(
              text: overName,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const TextSpan(text: ' melebihi batas '),
            TextSpan(
              text: formatRupiahTx(deficit),
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: Color(0xFF86EFAC),
              ),
            ),
            const TextSpan(
              text:
                  '. Batasi pengeluaran tambahan untuk pos ini hingga akhir bulan.',
            ),
          ],
        ),
      );
    }

    dynamic nearBudget;
    for (final b in budgets) {
      if (b['is_near_limit'] == true) {
        nearBudget = b;
        break;
      }
    }
    if (nearBudget != null) {
      final nearName = nearBudget['category_name']?.toString() ?? 'Kategori';
      return Text(
        'Pengeluaran $nearName sudah mendekati batas anggaran bulanan (80%+). Pantau terus pengeluaran harianmu.',
        style: const TextStyle(color: Colors.white, fontSize: 13, height: 1.4),
      );
    }

    if (budgets.isNotEmpty) {
      return const Text(
        'Seluruh pos anggaran dalam kondisi aman. Pertahankan ritme belanja agar target tabungan tercapai!',
        style: TextStyle(color: Colors.white, fontSize: 13, height: 1.4),
      );
    }

    return const Text(
      'Atur batas pos pengeluaran bulananmu agar arus kas tetap terencana dan terhindar dari pemborosan.',
      style: TextStyle(color: Colors.white, fontSize: 13, height: 1.4),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 8, bottom: 24),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF28238C),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.smart_toy_outlined,
                  size: 16,
                  color: Color(0xFF28238C),
                ),
              ),
              const SizedBox(width: 8),
              const Text(
                'Tips FinChat',
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const Spacer(),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.18),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text(
                  'Solusi Cepat',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _buildTipsContent(),
          const SizedBox(height: 16),
          Row(
            children: [
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: const Color(0xFF28238C),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                ),
                onPressed: onAdjustBudget,
                child: const Text(
                  'Alihkan Anggaran',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
                ),
              ),
              const Spacer(),
              TextButton(
                onPressed: onDismiss,
                child: const Text(
                  'Tutup',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
