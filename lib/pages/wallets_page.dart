import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import '../models/wallet.dart';
import '../services/api_service.dart';
import '../widgets/common/offline_banner.dart';
import '../widgets/wallets/wallet_adjust_balance_sheet.dart';
import '../widgets/wallets/wallet_archive_dialog.dart';
import '../widgets/wallets/wallet_form_sheet.dart';
import '../widgets/wallets/wallet_item_card.dart';
import '../widgets/wallets/wallet_mutations_sheet.dart';
import '../widgets/wallets/wallet_total_balance_card.dart';
import '../widgets/wallets/wallet_transfer_sheet.dart';

class WalletsPage extends StatefulWidget {
  const WalletsPage({super.key});

  @override
  State<WalletsPage> createState() => _WalletsPageState();
}

class _WalletsPageState extends State<WalletsPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final ValueNotifier<bool> _hideBalance = ValueNotifier<bool>(false);

  bool _loading = true;
  bool _isOffline = false;
  String? _error;

  double _totalBalance = 0;
  List<Wallet> _activeWallets = [];
  List<Wallet> _archivedWallets = [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadWallets();
  }

  @override
  void dispose() {
    _hideBalance.dispose();
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadWallets() async {
    setState(() {
      _loading = true;
      _isOffline = false;
      _error = null;
    });

    try {
      final res = await ApiService.getWallets(includeArchived: true);
      final rawWallets = res['wallets'] as List? ?? [];

      final List<Wallet> active = [];
      final List<Wallet> archived = [];

      for (final item in rawWallets) {
        if (item is Map<String, dynamic>) {
          final w = Wallet.fromJson(item);
          if (w.isArchived) {
            archived.add(w);
          } else {
            active.add(w);
          }
        }
      }

      if (!mounted) return;
      setState(() {
        _totalBalance = (res['total_balance'] is num)
            ? (res['total_balance'] as num).toDouble()
            : double.tryParse(res['total_balance']?.toString() ?? '0') ?? 0;
        _activeWallets = active;
        _archivedWallets = archived;
        _isOffline = false;
        _loading = false;
      });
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
          _error = e.toString().replaceFirst('Exception: ', '');
          _loading = false;
        });
      }
    }
  }

  Future<void> _showAddEditWalletDialog([Wallet? walletToEdit]) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => WalletFormSheet(walletToEdit: walletToEdit),
    );

    if (saved != true || !mounted) return;
    await _loadWallets();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          walletToEdit != null
              ? 'Dompet berhasil diubah'
              : 'Dompet baru berhasil dibuat',
        ),
        backgroundColor: const Color(0xFF10B981),
      ),
    );
  }

  Future<void> _showTransferDialog() async {
    if (_activeWallets.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Anda membutuhkan minimal 2 dompet aktif untuk melakukan transfer',
          ),
        ),
      );
      return;
    }

    final result = await showModalBottomSheet<WalletTransferResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => WalletTransferSheet(activeWallets: _activeWallets),
    );

    if (result == null || !mounted) return;
    await _loadWallets();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(result.message),
        backgroundColor: result.color,
      ),
    );
  }

  Future<void> _showAdjustBalanceDialog(Wallet wallet) async {
    final adjusted = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => WalletAdjustBalanceSheet(wallet: wallet),
    );

    if (adjusted != true || !mounted) return;
    await _loadWallets();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Saldo dompet berhasil diselaraskan'),
        backgroundColor: Color(0xFF10B981),
      ),
    );
  }

  void _showMutationsDialog(Wallet wallet) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => WalletMutationsSheet(wallet: wallet),
    );
  }

  Future<void> _confirmArchiveWallet(Wallet wallet) async {
    final otherWallets =
        _activeWallets.where((w) => w.id != wallet.id).toList();
    final updated = await showDialog<bool>(
      context: context,
      builder: (_) => WalletArchiveDialog(
        wallet: wallet,
        otherActiveWallets: otherWallets,
      ),
    );

    if (updated != true || !mounted) return;
    await _loadWallets();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          wallet.isArchived
              ? 'Dompet berhasil dipulihkan'
              : 'Dompet berhasil diarsipkan',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final bg = isDarkMode ? AppColors.bgDark : const Color(0xFFF8FAFC);
    final cardBg = isDarkMode ? AppColors.surfaceDark : Colors.white;
    final textColor =
        isDarkMode ? AppColors.textDarkPrimary : const Color(0xFF1E293B);
    final subtextColor =
        isDarkMode ? AppColors.textDarkSecondary : const Color(0xFF64748B);

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: cardBg,
        elevation: 0,
        title: Text(
          'Dompet & Sumber Dana',
          style: TextStyle(
            color: textColor,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_ios_new_rounded,
            color: textColor,
            size: 18,
          ),
          onPressed: () => Navigator.pop(context, true),
        ),
        actions: [
          IconButton(
            icon: const Icon(
              Icons.add_rounded,
              color: Color(0xFF4F46E5),
              size: 26,
            ),
            tooltip: 'Tambah Dompet',
            onPressed: _showAddEditWalletDialog,
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          labelColor: const Color(0xFF4F46E5),
          unselectedLabelColor: subtextColor,
          indicatorColor: const Color(0xFF4F46E5),
          indicatorWeight: 3,
          labelStyle:
              const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
          tabs: [
            Tab(text: 'Aktif (${_activeWallets.length})'),
            Tab(text: 'Diarsipkan (${_archivedWallets.length})'),
          ],
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(_error!, style: const TextStyle(color: Colors.red)),
                      const SizedBox(height: 12),
                      ElevatedButton(
                        onPressed: _loadWallets,
                        child: const Text('Coba Lagi'),
                      ),
                    ],
                  ),
                )
              : Column(
                  children: [
                    if (_isOffline) OfflineBanner(onRetry: _loadWallets),
                    Expanded(
                      child: RefreshIndicator(
                        onRefresh: _loadWallets,
                        child: TabBarView(
                          controller: _tabController,
                          children: [
                            _buildActiveTab(
                              isDarkMode: isDarkMode,
                              textColor: textColor,
                              subtextColor: subtextColor,
                            ),
                            _buildArchivedTab(
                              isDarkMode: isDarkMode,
                              subtextColor: subtextColor,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
    );
  }

  Widget _buildActiveTab({
    required bool isDarkMode,
    required Color textColor,
    required Color subtextColor,
  }) {
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                WalletTotalBalanceCard(
                  totalBalance: _totalBalance,
                  hideBalanceListenable: _hideBalance,
                  onToggleHideBalance: () =>
                      _hideBalance.value = !_hideBalance.value,
                  onTransfer: _showTransferDialog,
                  onAddWallet: _showAddEditWalletDialog,
                ),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Daftar Sumber Dana',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: textColor,
                      ),
                    ),
                    Text(
                      '${_activeWallets.length} Akun',
                      style: TextStyle(fontSize: 12, color: subtextColor),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
              ],
            ),
          ),
        ),
        if (_activeWallets.isEmpty)
          SliverToBoxAdapter(
            child: Container(
              padding: const EdgeInsets.all(32),
              alignment: Alignment.center,
              child: Column(
                children: [
                  Icon(
                    Icons.account_balance_wallet_outlined,
                    size: 48,
                    color: subtextColor,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Belum ada dompet aktif',
                    style: TextStyle(color: subtextColor),
                  ),
                ],
              ),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  final wallet = _activeWallets[index];
                  return WalletItemCard(
                    wallet: wallet,
                    isDarkMode: isDarkMode,
                    hideBalanceListenable: _hideBalance,
                    onMutations: () => _showMutationsDialog(wallet),
                    onAdjustBalance: () => _showAdjustBalanceDialog(wallet),
                    onEdit: () => _showAddEditWalletDialog(wallet),
                    onArchive: () => _confirmArchiveWallet(wallet),
                  );
                },
                childCount: _activeWallets.length,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildArchivedTab({
    required bool isDarkMode,
    required Color subtextColor,
  }) {
    if (_archivedWallets.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.archive_outlined, size: 48, color: subtextColor),
            const SizedBox(height: 12),
            Text(
              'Tidak ada dompet yang diarsipkan',
              style: TextStyle(fontSize: 13, color: subtextColor),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      itemCount: _archivedWallets.length,
      itemBuilder: (context, index) {
        final wallet = _archivedWallets[index];
        return WalletItemCard(
          wallet: wallet,
          isArchived: true,
          isDarkMode: isDarkMode,
          hideBalanceListenable: _hideBalance,
          onMutations: () => _showMutationsDialog(wallet),
          onAdjustBalance: () => _showAdjustBalanceDialog(wallet),
          onEdit: () => _showAddEditWalletDialog(wallet),
          onArchive: () => _confirmArchiveWallet(wallet),
        );
      },
    );
  }
}
