import 'dart:async';

import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import '../services/api_service.dart';
import '../services/notification_service.dart';
import '../utils/category_helper.dart';
import '../utils/date_helper.dart';
import '../widgets/common/offline_banner.dart';
import '../widgets/transactions/cash_flow_card.dart';
import '../widgets/transactions/filter_chip_bar.dart';
import '../widgets/transactions/transaction_group_card.dart';
import '../widgets/transactions/transaction_list_footer.dart';
import '../widgets/transactions/transaction_period_bar.dart';
import '../widgets/transactions/transaction_states.dart';
import 'add_transaction_page.dart';
import 'transaction_detail_page.dart';

class TransactionsPage extends StatefulWidget {
  const TransactionsPage({super.key});

  @override
  State<TransactionsPage> createState() => _TransactionsPageState();
}

class _TransactionsPageState extends State<TransactionsPage> {
  static const int _pageSize = 20;

  bool _loading = true;
  bool _isOffline = false;
  String? _error;

  /// Cache transaksi yang sudah di-parse & diurutkan sekali saat data dimuat
  /// agar filter/pencarian/pagination ringan di Android < 10.
  List<_ParsedTx> _parsedTransactions = const [];

  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  Timer? _searchDebounce;

  late final ValueNotifier<_TxFilterState> _filterNotifier;
  final ValueNotifier<int> _visibleLimitNotifier = ValueNotifier<int>(_pageSize);
  final ValueNotifier<String> _searchTextNotifier = ValueNotifier<String>('');
  final ValueNotifier<bool> _showSearchBarNotifier = ValueNotifier<bool>(false);
  final ValueNotifier<_ComputedTxData> _computedDataNotifier =
      ValueNotifier<_ComputedTxData>(_ComputedTxData.empty());

  // ── Lifecycle ───────────────────────────────────

  @override
  void initState() {
    super.initState();
    _filterNotifier = ValueNotifier<_TxFilterState>(_TxFilterState.initial());
    loadTransactions();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    _scrollController.dispose();
    _filterNotifier.dispose();
    _visibleLimitNotifier.dispose();
    _searchTextNotifier.dispose();
    _showSearchBarNotifier.dispose();
    _computedDataNotifier.dispose();
    super.dispose();
  }

  // ── Data ────────────────────────────────────────

  Future<void> loadTransactions() async {
    setState(() {
      _loading = true;
      _isOffline = false;
      _error = null;
    });

    try {
      final data = await ApiService.getTransactions();
      if (!mounted) return;

      final parsed = <_ParsedTx>[];
      for (final item in data) {
        final parsedDate = parseDate(item['date']);
        final normalizedDate = parsedDate == null
            ? null
            : DateTime(parsedDate.year, parsedDate.month, parsedDate.day);
        final sortTime = parseDateTime(item['created_at'], item['date']);
        final isIncome = item['type'] == 'income';
        final amount = amountValue(item['amount']);
        final cat = categoryName(item);
        final desc = item['description']?.toString().toLowerCase() ?? '';
        final wallet = item['wallet_name']?.toString().toLowerCase() ?? '';
        final src = paymentMethodName(item['source']).toLowerCase();
        final dateKey = normalizedDate == null
            ? 'unknown'
            : '${normalizedDate.year}-${normalizedDate.month.toString().padLeft(2, '0')}-${normalizedDate.day.toString().padLeft(2, '0')}';

        parsed.add(
          _ParsedTx(
            raw: item,
            date: normalizedDate,
            sortTime: sortTime,
            isIncome: isIncome,
            amount: amount,
            category: cat,
            categoryLower: cat.toLowerCase(),
            searchIndex: '$desc ${cat.toLowerCase()} $wallet $src',
            dateKey: dateKey,
          ),
        );
      }

      parsed.sort((a, b) => b.sortTime.compareTo(a.sortTime));
      _parsedTransactions = parsed;
      _visibleLimitNotifier.value = _pageSize;
      _recomputeData();

      setState(() {
        _isOffline = false;
        _loading = false;
      });
      final hasTxToday = NotificationService.hasTransactionInListToday(data);
      NotificationService.syncDailyTransactionReminder(
        hasTransactionToday: hasTxToday,
      );
    } catch (e) {
      if (!mounted) return;
      if (OfflineBanner.isNetworkError(e)) {
        setState(() {
          _isOffline = true;
          _error = null;
          _loading = false;
        });
      } else {
        setState(() {
          _loading = false;
          _error = e.toString();
        });
      }
    }
  }

  // ── Filter & Computation ────────────────────────

  void _updateFilter(_TxFilterState next) {
    _filterNotifier.value = next;
    _visibleLimitNotifier.value = _pageSize;
    _recomputeData();
  }

  void _recomputeData() {
    final filter = _filterNotifier.value;
    final range = _resolveDateRange(filter);
    final startDate = range.$1;
    final endDate = range.$2;

    final periodItems = <_ParsedTx>[];
    final availableCategories = <String>{};

    for (final tx in _parsedTransactions) {
      final d = tx.date;
      if (d == null) continue;
      if (d.isBefore(startDate) || d.isAfter(endDate)) continue;
      periodItems.add(tx);
      availableCategories.add(tx.category);
    }

    final query = filter.searchQuery.trim().toLowerCase();
    final catLower = filter.selectedCategory.toLowerCase();
    final filterIncome = filter.selectedType == 'Pemasukan';
    final filterExpense = filter.selectedType == 'Pengeluaran';

    final filteredItems = <_ParsedTx>[];
    double totalIncome = 0;
    double totalExpense = 0;
    int incomeCount = 0;
    int expenseCount = 0;

    for (final tx in periodItems) {
      if (filterIncome && !tx.isIncome) continue;
      if (filterExpense && tx.isIncome) continue;
      if (catLower.isNotEmpty && tx.categoryLower != catLower) continue;
      if (query.isNotEmpty && !tx.searchIndex.contains(query)) continue;

      filteredItems.add(tx);
      if (tx.isIncome) {
        totalIncome += tx.amount;
        incomeCount++;
      } else {
        totalExpense += tx.amount;
        expenseCount++;
      }
    }

    final sortedCategories = availableCategories.toList()..sort();

    _computedDataNotifier.value = _ComputedTxData(
      filteredItems: filteredItems,
      availableCategories: sortedCategories,
      totalIncome: totalIncome,
      totalExpense: totalExpense,
      incomeCount: incomeCount,
      expenseCount: expenseCount,
      hasSecondaryFilter: filter.hasSecondaryFilter,
    );
  }

  (DateTime, DateTime) _resolveDateRange(_TxFilterState filter) {
    final anchor = DateTime(
      filter.anchorDate.year,
      filter.anchorDate.month,
      filter.anchorDate.day,
    );

    switch (filter.periodMode) {
      case TransactionPeriodMode.today:
        return (anchor, anchor);
      case TransactionPeriodMode.last7Days:
        return (anchor.subtract(const Duration(days: 6)), anchor);
      case TransactionPeriodMode.month:
        final start = DateTime(anchor.year, anchor.month, 1);
        final end = DateTime(anchor.year, anchor.month + 1, 0);
        return (start, end);
      case TransactionPeriodMode.year:
        return (DateTime(anchor.year, 1, 1), DateTime(anchor.year, 12, 31));
      case TransactionPeriodMode.specificDate:
        final d = filter.selectedDate ?? anchor;
        final normalized = DateTime(d.year, d.month, d.day);
        return (normalized, normalized);
    }
  }

  String _shortWeekday(int weekday) {
    const days = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
    return days[(weekday - 1).clamp(0, 6)];
  }

  String _periodModeLabel(_TxFilterState filter) {
    switch (filter.periodMode) {
      case TransactionPeriodMode.today:
        final now = DateTime.now();
        final today = DateTime(now.year, now.month, now.day);
        final a = filter.anchorDate;
        final diff = today.difference(DateTime(a.year, a.month, a.day)).inDays;
        if (diff == 0) return 'Hari ini';
        if (diff == 1) return 'Kemarin';
        return 'Harian';
      case TransactionPeriodMode.last7Days:
        return '7 Hari';
      case TransactionPeriodMode.month:
        return 'Bulan Ini';
      case TransactionPeriodMode.year:
        return 'Tahun Ini';
      case TransactionPeriodMode.specificDate:
        return 'Kustom';
    }
  }

  String _navigatorLabel(_TxFilterState filter) {
    final range = _resolveDateRange(filter);
    final start = range.$1;
    final end = range.$2;

    switch (filter.periodMode) {
      case TransactionPeriodMode.today:
      case TransactionPeriodMode.specificDate:
        return '${_shortWeekday(start.weekday)}, ${start.day} ${monthName(start.month)}';
      case TransactionPeriodMode.last7Days:
        if (start.month == end.month) {
          return '${start.day} – ${end.day} ${monthName(end.month)}';
        }
        return '${start.day} ${monthName(start.month)} – ${end.day} ${monthName(end.month)}';
      case TransactionPeriodMode.month:
        return '${monthName(start.month)} ${start.year}';
      case TransactionPeriodMode.year:
        return '${start.year}';
    }
  }

  List<TransactionDateGroup> _buildDateGroups(
    List<_ParsedTx> items,
    int limit,
  ) {
    final count = items.length < limit ? items.length : limit;
    if (count == 0) return const [];

    final groups = <TransactionDateGroup>[];
    String? currentKey;
    String currentLabel = '';
    double currentNet = 0;
    var currentItems = <dynamic>[];

    for (int i = 0; i < count; i++) {
      final tx = items[i];
      if (tx.dateKey != currentKey) {
        if (currentKey != null) {
          groups.add(
            TransactionDateGroup(
              dateKey: currentKey,
              label: currentLabel,
              netAmount: currentNet,
              items: currentItems,
            ),
          );
        }
        currentKey = tx.dateKey;
        currentLabel = formatGroupDateLabel(tx.date);
        currentNet = tx.isIncome ? tx.amount : -tx.amount;
        currentItems = <dynamic>[tx.raw];
      } else {
        currentNet += tx.isIncome ? tx.amount : -tx.amount;
        currentItems.add(tx.raw);
      }
    }

    if (currentKey != null) {
      groups.add(
        TransactionDateGroup(
          dateKey: currentKey,
          label: currentLabel,
          netAmount: currentNet,
          items: currentItems,
        ),
      );
    }

    return groups;
  }

  // ── Actions ─────────────────────────────────────

  void _onSearchChanged(String value) {
    _searchTextNotifier.value = value;
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 150), () {
      if (!mounted) return;
      _updateFilter(_filterNotifier.value.copyWith(searchQuery: value));
    });
  }

  void _clearSearch() {
    _searchDebounce?.cancel();
    _searchController.clear();
    _searchTextNotifier.value = '';
    _updateFilter(_filterNotifier.value.copyWith(searchQuery: ''));
  }

  void _resetSecondaryFilters() {
    _searchDebounce?.cancel();
    _searchController.clear();
    _searchTextNotifier.value = '';
    _updateFilter(
      _filterNotifier.value.copyWith(
        selectedType: 'Semua',
        selectedCategory: '',
        searchQuery: '',
      ),
    );
  }

  void _toggleSearchBar() {
    final next = !_showSearchBarNotifier.value;
    _showSearchBarNotifier.value = next;
    if (!next && _searchController.text.isNotEmpty) {
      _clearSearch();
    }
  }

  void _stepPeriod(int delta) {
    final current = _filterNotifier.value;
    final a = current.anchorDate;
    DateTime nextAnchor;

    switch (current.periodMode) {
      case TransactionPeriodMode.today:
      case TransactionPeriodMode.specificDate:
        nextAnchor = a.add(Duration(days: delta));
        break;
      case TransactionPeriodMode.last7Days:
        nextAnchor = a.add(Duration(days: 7 * delta));
        break;
      case TransactionPeriodMode.month:
        nextAnchor = DateTime(a.year, a.month + delta, 1);
        break;
      case TransactionPeriodMode.year:
        nextAnchor = DateTime(a.year + delta, 1, 1);
        break;
    }

    _updateFilter(
      current.copyWith(
        anchorDate: nextAnchor,
        selectedMonth: DateTime(nextAnchor.year, nextAnchor.month),
        selectedDate: current.periodMode == TransactionPeriodMode.specificDate
            ? nextAnchor
            : null,
        clearSelectedDate:
            current.periodMode != TransactionPeriodMode.specificDate,
      ),
    );
  }

  Future<void> _openPeriodDropdown() async {
    final current = _filterNotifier.value;
    await showPeriodDropdownSheet(
      context: context,
      currentMode: current.periodMode,
      onSelectMode: (mode) {
        if (mode == TransactionPeriodMode.specificDate) {
          _pickSpecificDate();
          return;
        }
        final now = DateTime.now();
        final today = DateTime(now.year, now.month, now.day);
        _updateFilter(
          current.copyWith(
            periodMode: mode,
            anchorDate: today,
            selectedMonth: DateTime(today.year, today.month),
            clearSelectedDate: true,
          ),
        );
      },
    );
  }

  void _loadMoreTransactions() {
    _visibleLimitNotifier.value = _visibleLimitNotifier.value + _pageSize;
  }

  Future<void> _pickSpecificDate() async {
    final current = _filterNotifier.value;
    final selected = await showDatePicker(
      context: context,
      initialDate: current.selectedDate ?? current.anchorDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100, 12, 31),
      helpText: 'Pilih tanggal',
    );
    if (selected == null || !mounted) return;
    final normalized = DateTime(selected.year, selected.month, selected.day);
    _updateFilter(
      current.copyWith(
        periodMode: TransactionPeriodMode.specificDate,
        anchorDate: normalized,
        selectedMonth: DateTime(normalized.year, normalized.month),
        selectedDate: normalized,
      ),
    );
  }

  Future<void> _pickMonth() async {
    final current = _filterNotifier.value;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    int tempYear = current.selectedMonth.year;
    int tempMonth = current.selectedMonth.month;

    await showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (sheetCtx, setSheetState) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppColors.borderDark
                        : const Color(0xFFCBD5E1),
                    borderRadius: const BorderRadius.all(Radius.circular(10)),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'Pilih Bulan',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: Theme.of(sheetCtx).colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 16),

                // Tahun
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconButton(
                      onPressed: () => setSheetState(() => tempYear--),
                      icon: const Icon(Icons.chevron_left),
                    ),
                    Text(
                      '$tempYear',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: Theme.of(sheetCtx).colorScheme.onSurface,
                      ),
                    ),
                    IconButton(
                      onPressed: () => setSheetState(() => tempYear++),
                      icon: const Icon(Icons.chevron_right),
                    ),
                  ],
                ),

                const SizedBox(height: 8),

                // Grid bulan
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 4,
                    childAspectRatio: 2,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                  ),
                  itemCount: 12,
                  itemBuilder: (_, i) {
                    final m = i + 1;
                    final isSelected = m == tempMonth;
                    final selectedBg =
                        isDark ? AppColors.accent : AppColors.primaryBrand;
                    final selectedText =
                        isDark ? const Color(0xFF0F172A) : Colors.white;
                    final unselectedBg = isDark
                        ? AppColors.bgDark
                        : const Color(0xFFF1F5F9);
                    final unselectedText = isDark
                        ? AppColors.textDarkSecondary
                        : const Color(0xFF475569);

                    return GestureDetector(
                      onTap: () {
                        setSheetState(() => tempMonth = m);
                        _updateFilter(
                          _filterNotifier.value.copyWith(
                            periodMode: TransactionPeriodMode.month,
                            anchorDate: DateTime(tempYear, m, 1),
                            selectedMonth: DateTime(tempYear, m),
                            clearSelectedDate: true,
                          ),
                        );
                        Navigator.pop(sheetCtx);
                      },
                      child: Container(
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: isSelected ? selectedBg : unselectedBg,
                          borderRadius:
                              const BorderRadius.all(Radius.circular(8)),
                        ),
                        child: Text(
                          fullMonthName(m).substring(0, 3),
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: isSelected ? selectedText : unselectedText,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showCategoryPicker() async {
    final current = _filterNotifier.value;
    // Jika sudah ada kategori dipilih, langsung reset
    if (current.selectedCategory.isNotEmpty) {
      _updateFilter(current.copyWith(selectedCategory: ''));
      return;
    }

    final allCats = _computedDataNotifier.value.availableCategories;
    if (allCats.isEmpty) return;

    final isDark = Theme.of(context).brightness == Brightness.dark;

    await showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppColors.borderDark
                        : const Color(0xFFCBD5E1),
                    borderRadius: const BorderRadius.all(Radius.circular(10)),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Filter Kategori',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              Text(
                'Pilih kategori untuk menyaring transaksi',
                style: TextStyle(
                  fontSize: 12,
                  color: isDark
                      ? AppColors.textDarkSecondary
                      : AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: allCats.map((cat) {
                  return GestureDetector(
                    onTap: () {
                      _updateFilter(
                        _filterNotifier.value.copyWith(selectedCategory: cat),
                      );
                      Navigator.pop(ctx);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.bgDark : AppColors.bgLight,
                        borderRadius:
                            const BorderRadius.all(Radius.circular(12)),
                        border: Border.all(
                          color: isDark
                              ? AppColors.borderDark
                              : AppColors.borderLight,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            categoryIcon(cat),
                            size: 16,
                            color: isDark
                                ? const Color(0xFF818CF8)
                                : categoryIconColor(cat),
                          ),
                          const SizedBox(width: 7),
                          Text(
                            cat,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Theme.of(ctx).colorScheme.onSurface,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> openAddTransaction() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const AddTransactionPage()),
    );
    if (result == true && mounted) await loadTransactions();
  }

  Future<void> openDetail(dynamic item) async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TransactionDetailPage(transaction: item),
      ),
    );
    if (result == true && mounted) {
      await loadTransactions();
    }
  }

  // ── Build ────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? TransactionErrorState(
                    message: _error!,
                    onRetry: loadTransactions,
                  )
                : Column(
                    children: [
                      if (_isOffline) OfflineBanner(onRetry: loadTransactions),
                      Expanded(child: _buildBody()),
                    ],
                  ),
      ),
    );
  }

  // ── Body (Single CustomScrollView + Reactive Slivers) ───────

  Widget _buildBody() {
    return RefreshIndicator(
      onRefresh: loadTransactions,
      child: CustomScrollView(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          // 1. Header Judul & Tombol + Catat (tidak ikut rebuild saat filter berubah)
          SliverToBoxAdapter(
            child: _TransactionsPageHeader(onAddTap: openAddTransaction),
          ),

          // 2. Pengatur Periode Terpadu (Dropdown + < > + Search + Filter)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            sliver: SliverToBoxAdapter(
              child: ListenableBuilder(
                listenable: Listenable.merge([
                  _filterNotifier,
                  _showSearchBarNotifier,
                ]),
                builder: (_, __) {
                  final filter = _filterNotifier.value;
                  return TransactionPeriodBar(
                    mode: filter.periodMode,
                    modeLabel: _periodModeLabel(filter),
                    navigatorLabel: _navigatorLabel(filter),
                    isSearchOpen: _showSearchBarNotifier.value ||
                        filter.searchQuery.trim().isNotEmpty,
                    hasActiveCategory: filter.selectedCategory.isNotEmpty,
                    onOpenPeriodDropdown: _openPeriodDropdown,
                    onTapNavigatorLabel: () {
                      if (filter.periodMode == TransactionPeriodMode.month) {
                        _pickMonth();
                      } else if (filter.periodMode ==
                              TransactionPeriodMode.today ||
                          filter.periodMode ==
                              TransactionPeriodMode.specificDate) {
                        _pickSpecificDate();
                      } else {
                        _openPeriodDropdown();
                      }
                    },
                    onPrevPeriod: () => _stepPeriod(-1),
                    onNextPeriod: () => _stepPeriod(1),
                    onToggleSearch: _toggleSearchBar,
                    onTapFilter: _showCategoryPicker,
                  );
                },
              ),
            ),
          ),

          // 3. Kartu Arus Kas (menghitung 100% data sesuai periode/filter aktif)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            sliver: SliverToBoxAdapter(
              child: ValueListenableBuilder<_ComputedTxData>(
                valueListenable: _computedDataNotifier,
                builder: (_, computed, __) => CashFlowCard(
                  totalIncome: computed.totalIncome,
                  totalExpense: computed.totalExpense,
                  incomeCount: computed.incomeCount,
                  expenseCount: computed.expenseCount,
                ),
              ),
            ),
          ),

          // 4. Search Bar (muncul saat ikon search ditekan)
          SliverToBoxAdapter(
            child: ValueListenableBuilder<bool>(
              valueListenable: _showSearchBarNotifier,
              builder: (_, showSearch, __) {
                if (!showSearch) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  child: _TransactionsSearchBar(
                    controller: _searchController,
                    searchTextNotifier: _searchTextNotifier,
                    onChanged: _onSearchChanged,
                    onClear: _clearSearch,
                  ),
                );
              },
            ),
          ),

          // 5. Filter Chips (Semua / Pengeluaran / Pemasukan / Kategori)
          SliverPadding(
            padding: const EdgeInsets.only(bottom: 10),
            sliver: SliverToBoxAdapter(
              child: ValueListenableBuilder<_TxFilterState>(
                valueListenable: _filterNotifier,
                builder: (_, filter, __) => FilterChipBar(
                  selectedType: filter.selectedType,
                  onTypeChanged: (t) {
                    if (t == filter.selectedType) return;
                    _updateFilter(filter.copyWith(selectedType: t));
                  },
                  selectedCategory: filter.selectedCategory,
                  onCategoryTap: _showCategoryPicker,
                ),
              ),
            ),
          ),

          // 6. Baris Info Tipis (pengganti toggle ganda 7 Hari | 1 Bulan)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            sliver: SliverToBoxAdapter(
              child: ListenableBuilder(
                listenable: Listenable.merge([
                  _computedDataNotifier,
                  _visibleLimitNotifier,
                ]),
                builder: (_, __) {
                  final computed = _computedDataNotifier.value;
                  final totalCount = computed.filteredItems.length;
                  final limit = _visibleLimitNotifier.value;
                  final shownCount = totalCount < limit ? totalCount : limit;

                  if (totalCount == 0 && !computed.hasSecondaryFilter) {
                    return const SizedBox.shrink();
                  }

                  return TransactionListInfoBar(
                    shownCount: shownCount,
                    totalCount: totalCount,
                    hasSecondaryFilter: computed.hasSecondaryFilter,
                    onResetSecondaryFilters: _resetSecondaryFilters,
                  );
                },
              ),
            ),
          ),

          // 7. Daftar Grup Transaksi Terpaginasi (20 per batch)
          ListenableBuilder(
            listenable: Listenable.merge([
              _computedDataNotifier,
              _visibleLimitNotifier,
              _filterNotifier,
            ]),
            builder: (_, __) {
              final computed = _computedDataNotifier.value;
              final filter = _filterNotifier.value;
              final isDailyMode =
                  filter.periodMode == TransactionPeriodMode.today ||
                  filter.periodMode == TransactionPeriodMode.specificDate;
              final items = computed.filteredItems;

              if (items.isEmpty) {
                return SliverFillRemaining(
                  hasScrollBody: false,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const TransactionEmptyState(),
                      if (isDailyMode) ...[
                        const SizedBox(height: 8),
                        TextButton(
                          onPressed: () => _stepPeriod(-1),
                          child: const Text(
                            'Lihat kemarin',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primaryBrand,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                );
              }

              final limit = _visibleLimitNotifier.value;
              final groups = _buildDateGroups(items, limit);
              final remaining = (items.length - limit).clamp(0, items.length);
              final hasMore = remaining > 0;
              final extraFooter = hasMore || isDailyMode;

              return SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
                sliver: SliverList.builder(
                  itemCount: groups.length + (extraFooter ? 1 : 0),
                  itemBuilder: (_, index) {
                    if (index == groups.length) {
                      if (hasMore) {
                        return TransactionLoadMoreButton(
                          remainingCount: remaining,
                          batchSize: _pageSize,
                          onLoadMore: _loadMoreTransactions,
                        );
                      }
                      return Center(
                        child: TextButton(
                          onPressed: () => _stepPeriod(-1),
                          child: const Text(
                            'Lihat kemarin',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primaryBrand,
                            ),
                          ),
                        ),
                      );
                    }
                    return TransactionGroupCard(
                      group: groups[index],
                      onTapItem: openDetail,
                    );
                  },
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

// ── Private Header & Search Sub-widgets ───────────────────────────

class _TransactionsPageHeader extends StatelessWidget {
  final VoidCallback onAddTap;

  const _TransactionsPageHeader({required this.onAddTap});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final titleColor = Theme.of(context).colorScheme.onSurface;
    final subtitleColor =
        isDark ? AppColors.textDarkSecondary : AppColors.primaryBrand;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Riwayat Transaksi',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                    color: titleColor,
                  ),
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        color: AppColors.accent,
                        shape: BoxShape.circle,
                      ),
                      child: SizedBox(width: 6, height: 6),
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        'Sinkronisasi otomatis real-time',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: subtitleColor,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Material(
            color: AppColors.primaryBrand,
            borderRadius: const BorderRadius.all(Radius.circular(14)),
            child: InkWell(
              onTap: onAddTap,
              borderRadius: const BorderRadius.all(Radius.circular(14)),
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.add_rounded, size: 16, color: Colors.white),
                    SizedBox(width: 5),
                    Text(
                      'Catat',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TransactionsSearchBar extends StatelessWidget {
  final TextEditingController controller;
  final ValueNotifier<String> searchTextNotifier;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  const _TransactionsSearchBar({
    required this.controller,
    required this.searchTextNotifier,
    required this.onChanged,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final onSurface = Theme.of(context).colorScheme.onSurface;
    final borderColor = isDark ? AppColors.borderDark : AppColors.borderLight;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: const BorderRadius.all(Radius.circular(14)),
        border: Border.all(color: borderColor),
      ),
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        textInputAction: TextInputAction.search,
        style: TextStyle(fontSize: 13, color: onSurface),
        decoration: InputDecoration(
          hintText: 'Cari transaksi, kategori, metode...',
          hintStyle: TextStyle(
            fontSize: 12.5,
            color: onSurface.withOpacity(0.45),
          ),
          prefixIcon: Icon(
            Icons.search_rounded,
            size: 20,
            color: onSurface.withOpacity(0.6),
          ),
          suffixIcon: ValueListenableBuilder<String>(
            valueListenable: searchTextNotifier,
            builder: (_, value, __) {
              if (value.isEmpty) return const SizedBox.shrink();
              return IconButton(
                onPressed: onClear,
                icon: Icon(
                  Icons.close_rounded,
                  size: 18,
                  color: onSurface.withOpacity(0.55),
                ),
                tooltip: 'Hapus pencarian',
              );
            },
          ),
          filled: false,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(vertical: 13),
        ),
      ),
    );
  }
}

// ── Private Immutable Models ──────────────────────────────────────

class _ParsedTx {
  final dynamic raw;
  final DateTime? date;
  final DateTime sortTime;
  final bool isIncome;
  final double amount;
  final String category;
  final String categoryLower;
  final String searchIndex;
  final String dateKey;

  const _ParsedTx({
    required this.raw,
    required this.date,
    required this.sortTime,
    required this.isIncome,
    required this.amount,
    required this.category,
    required this.categoryLower,
    required this.searchIndex,
    required this.dateKey,
  });
}

class _TxFilterState {
  final TransactionPeriodMode periodMode;
  final DateTime anchorDate;
  final DateTime selectedMonth;
  final DateTime? selectedDate;
  final String selectedType;
  final String selectedCategory;
  final String searchQuery;

  const _TxFilterState({
    required this.periodMode,
    required this.anchorDate,
    required this.selectedMonth,
    required this.selectedDate,
    required this.selectedType,
    required this.selectedCategory,
    required this.searchQuery,
  });

  factory _TxFilterState.initial() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return _TxFilterState(
      periodMode: TransactionPeriodMode.today,
      anchorDate: today,
      selectedMonth: DateTime(now.year, now.month),
      selectedDate: null,
      selectedType: 'Semua',
      selectedCategory: '',
      searchQuery: '',
    );
  }

  bool get hasSecondaryFilter =>
      selectedType != 'Semua' ||
      selectedCategory.isNotEmpty ||
      searchQuery.trim().isNotEmpty;

  _TxFilterState copyWith({
    TransactionPeriodMode? periodMode,
    DateTime? anchorDate,
    DateTime? selectedMonth,
    DateTime? selectedDate,
    bool clearSelectedDate = false,
    String? selectedType,
    String? selectedCategory,
    String? searchQuery,
  }) {
    return _TxFilterState(
      periodMode: periodMode ?? this.periodMode,
      anchorDate: anchorDate ?? this.anchorDate,
      selectedMonth: selectedMonth ?? this.selectedMonth,
      selectedDate:
          clearSelectedDate ? null : (selectedDate ?? this.selectedDate),
      selectedType: selectedType ?? this.selectedType,
      selectedCategory: selectedCategory ?? this.selectedCategory,
      searchQuery: searchQuery ?? this.searchQuery,
    );
  }
}

class _ComputedTxData {
  final List<_ParsedTx> filteredItems;
  final List<String> availableCategories;
  final double totalIncome;
  final double totalExpense;
  final int incomeCount;
  final int expenseCount;
  final bool hasSecondaryFilter;

  const _ComputedTxData({
    required this.filteredItems,
    required this.availableCategories,
    required this.totalIncome,
    required this.totalExpense,
    required this.incomeCount,
    required this.expenseCount,
    required this.hasSecondaryFilter,
  });

  factory _ComputedTxData.empty() {
    return const _ComputedTxData(
      filteredItems: [],
      availableCategories: [],
      totalIncome: 0,
      totalExpense: 0,
      incomeCount: 0,
      expenseCount: 0,
      hasSecondaryFilter: false,
    );
  }
}
