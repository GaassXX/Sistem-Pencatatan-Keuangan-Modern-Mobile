import 'package:flutter/material.dart';

import '../../constants/app_colors.dart';
import '../../services/currency_service.dart';

class CurrencyPickerSheet extends StatefulWidget {
  final bool isDarkMode;
  final Color primaryText;
  final Color secondaryText;
  final Color softLime;

  const CurrencyPickerSheet({
    super.key,
    required this.isDarkMode,
    required this.primaryText,
    required this.secondaryText,
    required this.softLime,
  });

  @override
  State<CurrencyPickerSheet> createState() => _CurrencyPickerSheetState();
}

class _CurrencyPickerSheetState extends State<CurrencyPickerSheet> {
  final TextEditingController _searchCtrl = TextEditingController();
  final ValueNotifier<String> _searchQuery = ValueNotifier<String>('');
  final ValueNotifier<int> _filterTab = ValueNotifier<int>(0); // 0 = Semua, 1 = Populer

  late final int _popularCount;

  @override
  void initState() {
    super.initState();
    _popularCount =
        CurrencyService.currencies.where((c) => c.isPopular).length;
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _searchQuery.dispose();
    _filterTab.dispose();
    super.dispose();
  }

  String _formatRateText(CurrencyModel c) {
    if (c.code == 'IDR') return 'Mata Uang Utama';
    final roundedRate = c.rateToIdr >= 100
        ? c.rateToIdr.toStringAsFixed(0).replaceAllMapped(
              RegExp(r'\B(?=(\d{3})+(?!\d))'),
              (_) => '.',
            )
        : c.rateToIdr.toString();
    return '1 ${c.code} ≈ Rp $roundedRate';
  }

  @override
  Widget build(BuildContext context) {
    final active = CurrencyService.current;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.85,
      ),
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 14),
          Center(
            child: Container(
              width: 45,
              height: 5,
              decoration: BoxDecoration(
                color: widget.secondaryText.withOpacity(0.3),
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 10),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Mata Uang Tampilan',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: widget.primaryText,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Konversi tampilan global. Data asli tetap tersimpan dalam Rupiah.',
                        style: TextStyle(
                          fontSize: 12,
                          color: widget.secondaryText,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: Icon(Icons.close_rounded, color: widget.secondaryText),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
            child: ValueListenableBuilder<String>(
              valueListenable: _searchQuery,
              builder: (_, queryVal, __) {
                return TextField(
                  controller: _searchCtrl,
                  onChanged: (val) => _searchQuery.value = val,
                  style: TextStyle(color: widget.primaryText, fontSize: 14),
                  decoration: InputDecoration(
                    hintText: 'Cari mata uang (misal: USD, Yen, Euro)...',
                    hintStyle:
                        TextStyle(color: widget.secondaryText, fontSize: 13),
                    prefixIcon: Icon(
                      Icons.search_rounded,
                      color: widget.secondaryText,
                      size: 20,
                    ),
                    suffixIcon: queryVal.isNotEmpty
                        ? IconButton(
                            icon: Icon(
                              Icons.clear_rounded,
                              color: widget.secondaryText,
                              size: 18,
                            ),
                            onPressed: () {
                              _searchCtrl.clear();
                              _searchQuery.value = '';
                            },
                          )
                        : null,
                    filled: true,
                    fillColor: widget.isDarkMode
                        ? AppColors.surfaceDarkHigh
                        : const Color(0xFFF1F5F9),
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                );
              },
            ),
          ),
          ValueListenableBuilder<int>(
            valueListenable: _filterTab,
            builder: (_, currentTab, __) {
              return Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                child: Row(
                  children: [
                    _CurrencyFilterChip(
                      label: 'Semua (${CurrencyService.currencies.length})',
                      selected: currentTab == 0,
                      isDarkMode: widget.isDarkMode,
                      secondaryText: widget.secondaryText,
                      onTap: () => _filterTab.value = 0,
                    ),
                    const SizedBox(width: 8),
                    _CurrencyFilterChip(
                      label: 'Populer ($_popularCount)',
                      selected: currentTab == 1,
                      isDarkMode: widget.isDarkMode,
                      secondaryText: widget.secondaryText,
                      onTap: () => _filterTab.value = 1,
                    ),
                  ],
                ),
              );
            },
          ),
          const Divider(height: 1),
          Expanded(
            child: ListenableBuilder(
              listenable: Listenable.merge([_searchQuery, _filterTab]),
              builder: (context, _) {
                final query = _searchQuery.value.trim().toLowerCase();
                final tab = _filterTab.value;

                final filteredList = CurrencyService.currencies.where((c) {
                  if (tab == 1 && !c.isPopular) return false;
                  if (query.isEmpty) return true;
                  return c.code.toLowerCase().contains(query) ||
                      c.name.toLowerCase().contains(query) ||
                      c.symbol.toLowerCase().contains(query);
                }).toList();

                if (filteredList.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'Mata uang "${_searchQuery.value}" tidak ditemukan',
                        style: TextStyle(
                          color: widget.secondaryText,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  );
                }

                return ListView.separated(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  itemCount: filteredList.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, i) {
                    final c = filteredList[i];
                    final isSelected = c.code == active.code;
                    final rateText = _formatRateText(c);

                    return InkWell(
                      onTap: () async {
                        await CurrencyService.setCurrency(c);
                        if (!context.mounted) return;
                        Navigator.pop(context, c);
                      },
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? widget.softLime
                              : (widget.isDarkMode
                                  ? AppColors.surfaceDarkHigh
                                  : const Color(0xFFF8FAFC)),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: isSelected
                                ? AppColors.primaryBrand
                                : (widget.isDarkMode
                                    ? AppColors.borderDark
                                    : AppColors.borderLight),
                            width: isSelected ? 1.5 : 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            Text(c.flag, style: const TextStyle(fontSize: 26)),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(
                                        c.code,
                                        style: TextStyle(
                                          color: widget.primaryText,
                                          fontSize: 15,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: widget.isDarkMode
                                              ? AppColors.surfaceDark
                                              : Colors.white,
                                          borderRadius:
                                              BorderRadius.circular(6),
                                          border: Border.all(
                                            color: widget.isDarkMode
                                                ? AppColors.borderDark
                                                : AppColors.borderLight,
                                          ),
                                        ),
                                        child: Text(
                                          c.symbol,
                                          style: const TextStyle(
                                            color: AppColors.primaryBrand,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    c.name,
                                    style: TextStyle(
                                      color: widget.secondaryText,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    rateText,
                                    style: TextStyle(
                                      color: c.code == 'IDR'
                                          ? AppColors.accent
                                          : widget.secondaryText
                                              .withOpacity(0.8),
                                      fontSize: 11,
                                      fontWeight: c.code == 'IDR'
                                          ? FontWeight.w700
                                          : FontWeight.w400,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (isSelected)
                              const Icon(
                                Icons.check_circle_rounded,
                                color: AppColors.primaryBrand,
                                size: 22,
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _CurrencyFilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final bool isDarkMode;
  final Color secondaryText;
  final VoidCallback onTap;

  const _CurrencyFilterChip({
    required this.label,
    required this.selected,
    required this.isDarkMode,
    required this.secondaryText,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.primaryBrand
              : (isDarkMode
                  ? AppColors.surfaceDarkHigh
                  : const Color(0xFFF1F5F9)),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : secondaryText,
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}
