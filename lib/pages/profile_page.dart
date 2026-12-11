import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../constants/app_colors.dart';
import '../models/user.dart';
import '../services/api_service.dart';
import '../services/currency_service.dart';
import '../services/notification_service.dart';
import '../services/permission_service.dart';
import '../widgets/profile/category_management_sheet.dart';
import '../widgets/profile/change_password_sheet.dart';
import '../widgets/profile/change_photo_sheet.dart';
import '../widgets/profile/currency_picker_sheet.dart';
import '../widgets/profile/delete_account_sheet.dart';
import '../widgets/profile/edit_profile_sheet.dart';
import '../widgets/profile/menu_card.dart';
import '../widgets/profile/notification_settings_sheet.dart';
import '../widgets/profile/profile_card.dart';
import '../widgets/profile/stat_card.dart';
import '../widgets/profile/theme_picker_sheet.dart';
import 'budget_page.dart';
import 'guide_page.dart';
import 'login_page.dart';
import 'savings_page.dart';
import 'wallets_page.dart';

class ProfilePage extends StatefulWidget {
  final User user;

  const ProfilePage({
    super.key,
    required this.user,
  });

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  bool _loading = true;
  late User _currentUser;

  int _transactionCount = 0;
  int _walletCount = 0;
  int _savingCount = 0;

  @override
  void initState() {
    super.initState();
    _currentUser = widget.user;
    _loadStats();
    _fetchFreshProfile();
  }

  Future<void> _fetchFreshProfile() async {
    try {
      final res = await ApiService.getProfile();
      if (res['data'] is Map<String, dynamic>) {
        if (!mounted) return;
        setState(() {
          _currentUser = User.fromJson(Map<String, dynamic>.from(res['data']));
        });
      }
    } catch (_) {}
  }

  Future<void> _loadStats() async {
    try {
      final results = await Future.wait([
        ApiService.getTransactions(),
        ApiService.getWallets(),
        ApiService.getSavings(),
      ]);

      final transactions = results[0] as List<dynamic>? ?? [];
      final walletsData = results[1] as Map<String, dynamic>? ?? {};
      final rawWallets = walletsData['wallets'] as List<dynamic>? ?? [];
      final savings = results[2] as List<dynamic>? ?? [];

      if (!mounted) return;
      setState(() {
        _transactionCount = transactions.length;
        _walletCount = rawWallets.length;
        _savingCount = savings.length;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
      });
    }
  }

  bool get isDarkMode => Theme.of(context).brightness == Brightness.dark;
  Color get backgroundColor => isDarkMode ? AppColors.bgDark : AppColors.bgLight;
  Color get cardColor =>
      isDarkMode ? AppColors.surfaceDark : AppColors.surfaceLight;
  Color get primaryText =>
      isDarkMode ? AppColors.textDarkPrimary : AppColors.textPrimary;
  Color get secondaryText =>
      isDarkMode ? AppColors.textDarkSecondary : AppColors.textSecondary;
  Color get limeColor => AppColors.accent;
  Color get softLime => isDarkMode
      ? const Color(0xFF312E81).withOpacity(0.4)
      : const Color(0xFFEEF2FF);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: backgroundColor,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            await Future.wait([
              _loadStats(),
              _fetchFreshProfile(),
            ]);
          },
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 100),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'PENGATURAN PENGGUNA',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                    color: secondaryText,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Profil & Preferensi',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                    color: primaryText,
                  ),
                ),
                const SizedBox(height: 16),
                ProfileCard(
                  user: _currentUser,
                  isDarkMode: isDarkMode,
                  cardColor: cardColor,
                  softLime: softLime,
                  limeColor: limeColor,
                  primaryText: primaryText,
                  secondaryText: secondaryText,
                  onChangePhoto: _showChangePhoto,
                  onEditProfile: _editProfile,
                ),
                const SizedBox(height: 14),
                _buildStats(),
                const SizedBox(height: 24),
                _buildSectionHeader(
                  'REKENING & DOMPET',
                  _loading ? '...' : '$_walletCount Sumber Dana',
                ),
                const SizedBox(height: 10),
                _buildAccountCard(),
                const SizedBox(height: 24),
                _buildSectionHeader('PERENCANAAN FINANSIAL', ''),
                const SizedBox(height: 10),
                _buildPlanningCard(),
                const SizedBox(height: 24),
                _buildSectionHeader('AKUN & PREFERENSI', ''),
                const SizedBox(height: 10),
                _buildPreferenceCard(),
                const SizedBox(height: 24),
                _buildSectionHeader('KEAMANAN & BANTUAN', ''),
                const SizedBox(height: 10),
                _buildSecurityCard(),
                const SizedBox(height: 24),
                _buildLogoutButton(),
                const SizedBox(height: 32),
                _ProfileAppFooter(secondaryText: secondaryText),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStats() {
    return Row(
      children: [
        Expanded(
          child: StatCard(
            value: _loading ? '...' : '$_transactionCount',
            label: 'Transaksi',
            valueColor: primaryText,
            cardColor: cardColor,
            secondaryText: secondaryText,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: StatCard(
            value: _loading ? '...' : '$_walletCount',
            label: 'Dompet',
            valueColor: primaryText,
            cardColor: cardColor,
            secondaryText: secondaryText,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: StatCard(
            value: _loading ? '...' : '$_savingCount',
            label: 'Tabungan',
            valueColor: isDarkMode ? limeColor : const Color(0xFF16A34A),
            cardColor: cardColor,
            secondaryText: secondaryText,
          ),
        ),
      ],
    );
  }

  Widget _buildSectionHeader(String title, String action) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.8,
            color: secondaryText,
          ),
        ),
        if (action.isNotEmpty)
          Text(
            action,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: isDarkMode ? limeColor : const Color(0xFF16A34A),
            ),
          ),
      ],
    );
  }

  Widget _buildAccountCard() {
    return MenuCard(
      cardColor: cardColor,
      children: [
        MenuItem(
          icon: Icons.account_balance_wallet_outlined,
          title: 'Sumber Dana / Dompet',
          subtitle: 'Kelola rekening, e-wallet, dan uang tunai',
          onTap: () async {
            await Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const WalletsPage()),
            );
            _loadStats();
          },
          softLime: softLime,
          primaryText: primaryText,
          secondaryText: secondaryText,
        ),
        const Divider(height: 1, indent: 54),
        ValueListenableBuilder<CurrencyModel>(
          valueListenable: CurrencyService.currencyNotifier,
          builder: (context, activeCurrency, _) {
            final isIdr = activeCurrency.code == 'IDR';
            return MenuItem(
              icon: Icons.currency_exchange_rounded,
              title: 'Mata Uang (Multi-Currency)',
              subtitle: isIdr
                  ? 'Mata Uang Aktif: IDR (Rp)'
                  : 'Mata Uang Aktif: ${activeCurrency.code} (${activeCurrency.symbol})',
              onTap: _showCurrencySheet,
              softLime: softLime,
              primaryText: primaryText,
              secondaryText: secondaryText,
            );
          },
        ),
      ],
    );
  }

  Widget _buildPlanningCard() {
    return MenuCard(
      cardColor: cardColor,
      children: [
        MenuItemWithBadge(
          icon: Icons.pie_chart_outline_rounded,
          title: 'Anggaran Bulanan',
          subtitle: 'Atur batas maksimal pengeluaran',
          badge: 'Aktif',
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const BudgetPage()),
            );
          },
          softLime: softLime,
          limeColor: limeColor,
          primaryText: primaryText,
          secondaryText: secondaryText,
        ),
        const Divider(height: 1, indent: 54),
        MenuItem(
          icon: Icons.savings_outlined,
          title: 'Target Tabungan',
          subtitle: 'Pantau impian & simpanan masa depan',
          onTap: () async {
            await Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SavingsPage()),
            );
            _loadStats();
          },
          softLime: softLime,
          primaryText: primaryText,
          secondaryText: secondaryText,
        ),
      ],
    );
  }

  Widget _buildPreferenceCard() {
    return MenuCard(
      cardColor: cardColor,
      children: [
        MenuItem(
          icon: Icons.category_outlined,
          title: 'Kategori Transaksi',
          subtitle: 'Kelola, ubah & hapus kategori',
          onTap: _showCategoryManagementSheet,
          softLime: softLime,
          primaryText: primaryText,
          secondaryText: secondaryText,
        ),
        const Divider(height: 1, indent: 54),
        MenuItem(
          icon: Icons.dark_mode_outlined,
          title: 'Tampilan & Tema',
          subtitle: isDarkMode ? 'Mode Gelap' : 'Mode Terang',
          onTap: _showThemeSheet,
          softLime: softLime,
          primaryText: primaryText,
          secondaryText: secondaryText,
        ),
        const Divider(height: 1, indent: 54),
        MenuItem(
          icon: Icons.notifications_none_rounded,
          title: 'Notifikasi & Pengingat',
          subtitle: 'Pengingat & persetujuan aktif',
          onTap: _showNotificationSettingsSheet,
          softLime: softLime,
          primaryText: primaryText,
          secondaryText: secondaryText,
        ),
      ],
    );
  }

  Widget _buildSecurityCard() {
    return MenuCard(
      cardColor: cardColor,
      children: [
        MenuItem(
          icon: Icons.menu_book_rounded,
          title: 'Panduan Penggunaan',
          subtitle: 'Cara pakai FinChat & tips cepat',
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const GuidePage()),
            );
          },
          softLime: softLime,
          primaryText: primaryText,
          secondaryText: secondaryText,
        ),
        const Divider(height: 1, indent: 54),
        MenuItem(
          icon: Icons.lock_outline_rounded,
          title: 'Ubah Kata Sandi',
          subtitle: 'Perbarui sandi atau verifikasi via OTP email',
          onTap: _showChangePasswordSheet,
          softLime: softLime,
          primaryText: primaryText,
          secondaryText: secondaryText,
        ),
        const Divider(height: 1, indent: 54),
        MenuItem(
          icon: Icons.delete_forever_outlined,
          title: 'Hapus Akun Permanen',
          subtitle: 'Hapus akun, data keuangan & cabut email terdaftar',
          onTap: _showDeleteAccountSheet,
          softLime: softLime,
          primaryText: primaryText,
          secondaryText: secondaryText,
          iconBgColor: isDarkMode
              ? AppColors.expense.withOpacity(0.16)
              : AppColors.expenseLight,
          iconColor: AppColors.expense,
          titleColor: AppColors.expense,
        ),
      ],
    );
  }

  Widget _buildLogoutButton() {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: _confirmLogout,
        style: OutlinedButton.styleFrom(
          side: const BorderSide(color: Colors.redAccent, width: 1.5),
          padding: const EdgeInsets.symmetric(vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        icon: const Icon(
          Icons.logout_rounded,
          color: Colors.redAccent,
          size: 18,
        ),
        label: const Text(
          'Keluar dari Akun',
          style: TextStyle(
            color: Colors.redAccent,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  Future<void> _editProfile() async {
    final updatedUser = await showModalBottomSheet<User>(
      context: context,
      isScrollControlled: true,
      backgroundColor: cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => EditProfileSheet(
        user: _currentUser,
        isDarkMode: isDarkMode,
        softLime: softLime,
        primaryText: primaryText,
        secondaryText: secondaryText,
        onChangePhoto: _pickAndUploadAvatarFromSheet,
        onDeletePhoto: () => _deleteAvatarAction(showSnackBar: false),
      ),
    );

    if (updatedUser != null && mounted) {
      setState(() => _currentUser = updatedUser);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Profil berhasil diperbarui!'),
          backgroundColor: Color(0xFF10B981),
        ),
      );
    }
  }

  Future<void> _showChangePasswordSheet() async {
    final successMessage = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => ChangePasswordSheet(
        userEmail: _currentUser.email,
        isDarkMode: isDarkMode,
        softLime: softLime,
        primaryText: primaryText,
        secondaryText: secondaryText,
      ),
    );

    if (successMessage != null && successMessage.isNotEmpty && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(successMessage),
          backgroundColor: const Color(0xFF10B981),
        ),
      );
    }
  }

  Future<String?> _pickAndUploadAvatarFromSheet() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetCtx) => ChangePhotoSheet(
        hasAvatar: false,
        primaryText: primaryText,
        secondaryText: secondaryText,
        onPickCamera: () => Navigator.pop(sheetCtx, ImageSource.camera),
        onPickGallery: () => Navigator.pop(sheetCtx, ImageSource.gallery),
        onDeleteAvatar: () => Navigator.pop(sheetCtx),
      ),
    );

    if (source == null || !mounted) return null;
    return _uploadAvatarFromSource(source, showSnackBar: false);
  }

  Future<String?> _uploadAvatarFromSource(
    ImageSource source, {
    bool showSnackBar = true,
  }) async {
    if (!mounted) return null;
    File? tempFile;
    try {
      final bool hasPermission;
      if (source == ImageSource.camera) {
        hasPermission =
            await PermissionService.requestCameraPermission(context);
      } else {
        hasPermission =
            await PermissionService.requestPhotosPermission(context);
      }

      if (!hasPermission || !mounted) return null;

      final picker = ImagePicker();
      final pickedFile = await picker.pickImage(
        source: source,
        maxWidth: ChangePhotoSheet.avatarMaxWidth,
        maxHeight: ChangePhotoSheet.avatarMaxHeight,
        imageQuality: ChangePhotoSheet.avatarImageQuality,
      );

      if (pickedFile == null) return null;
      tempFile = File(pickedFile.path);
      if (!mounted) return null;

      if (showSnackBar) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Row(
              children: [
                SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                ),
                SizedBox(width: 12),
                Text('Mengunggah foto profil...'),
              ],
            ),
            duration: Duration(seconds: 15),
          ),
        );
      }

      final res = await ApiService.uploadAvatar(tempFile);
      if (!mounted) return null;

      if (showSnackBar) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
      }

      if (res['data'] != null && res['data']['avatar_url'] != null) {
        final newUrl = res['data']['avatar_url']?.toString();
        setState(() {
          _currentUser = _currentUser.copyWith(avatarUrl: newUrl);
        });
      } else {
        await _fetchFreshProfile();
      }

      if (!mounted) return _currentUser.avatarUrl;
      if (showSnackBar) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              res['message']?.toString() ?? 'Foto profil berhasil diperbarui!',
            ),
            backgroundColor: const Color(0xFF059669),
          ),
        );
      }
      return _currentUser.avatarUrl;
    } catch (e) {
      if (!mounted) return null;
      if (showSnackBar) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceAll('Exception:', '').trim()),
          backgroundColor: Colors.red,
        ),
      );
      return null;
    } finally {
      if (tempFile != null) {
        try {
          if (await tempFile.exists()) {
            await tempFile.delete();
          }
        } catch (_) {}
      }
    }
  }

  Future<void> _pickAndUploadAvatar(ImageSource source) async {
    Navigator.pop(context);
    await _uploadAvatarFromSource(source, showSnackBar: true);
  }

  Future<bool> _deleteAvatarAction({bool showSnackBar = true}) async {
    try {
      final res = await ApiService.deleteAvatar();
      if (!mounted) return false;

      if (res['data'] != null && res['data']['avatar_url'] != null) {
        setState(() {
          _currentUser = _currentUser.copyWith(
            avatarUrl: res['data']['avatar_url']?.toString(),
          );
        });
      } else {
        setState(() {
          _currentUser = _currentUser.copyWith(clearAvatar: true);
        });
      }

      if (showSnackBar) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              res['message']?.toString() ?? 'Foto profil berhasil dihapus',
            ),
            backgroundColor: const Color(0xFF059669),
          ),
        );
      }
      return true;
    } catch (e) {
      if (!mounted) return false;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceAll('Exception:', '').trim()),
          backgroundColor: Colors.red,
        ),
      );
      return false;
    }
  }

  Future<void> _deleteAvatar() async {
    Navigator.pop(context);
    await _deleteAvatarAction(showSnackBar: true);
  }

  void _showChangePhoto() {
    final hasAvatar =
        _currentUser.avatarUrl != null && _currentUser.avatarUrl!.isNotEmpty;
    showModalBottomSheet(
      context: context,
      backgroundColor: cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => ChangePhotoSheet(
        hasAvatar: hasAvatar,
        primaryText: primaryText,
        secondaryText: secondaryText,
        onPickCamera: () => _pickAndUploadAvatar(ImageSource.camera),
        onPickGallery: () => _pickAndUploadAvatar(ImageSource.gallery),
        onDeleteAvatar: _deleteAvatar,
      ),
    );
  }

  void _showCategoryManagementSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => CategoryManagementSheet(
        isDarkMode: isDarkMode,
        cardColor: cardColor,
        primaryText: primaryText,
        secondaryText: secondaryText,
        limeColor: limeColor,
        softLime: softLime,
      ),
    );
  }

  void _showThemeSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => ThemePickerSheet(
        isDarkMode: isDarkMode,
        primaryText: primaryText,
        secondaryText: secondaryText,
        softLime: softLime,
        limeColor: limeColor,
      ),
    );
  }

  Future<void> _showCurrencySheet() async {
    final selected = await showModalBottomSheet<CurrencyModel>(
      context: context,
      isScrollControlled: true,
      backgroundColor: cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => CurrencyPickerSheet(
        isDarkMode: isDarkMode,
        primaryText: primaryText,
        secondaryText: secondaryText,
        softLime: softLime,
      ),
    );

    if (selected != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Mata uang diubah ke ${selected.flag} ${selected.code} - ${selected.name}',
          ),
          backgroundColor: AppColors.primaryBrand,
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _showNotificationSettingsSheet() async {
    final isGranted = await PermissionService.isNotificationGranted();
    final dailyEnabled = await NotificationService.isDailyReminderEnabled();

    if (!mounted) return;

    showModalBottomSheet(
      context: context,
      backgroundColor: cardColor,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => NotificationSettingsSheet(
        initialGranted: isGranted,
        initialDailyEnabled: dailyEnabled,
        isDarkMode: isDarkMode,
        limeColor: limeColor,
        primaryText: primaryText,
        secondaryText: secondaryText,
      ),
    );
  }

  Future<void> _showDeleteAccountSheet() async {
    final deleted = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => DeleteAccountSheet(
        user: _currentUser,
        isDarkMode: isDarkMode,
        primaryText: primaryText,
        secondaryText: secondaryText,
      ),
    );

    if (deleted == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Akun dan email terdaftar Anda telah dihapus permanen dari FinChat.',
          ),
          backgroundColor: AppColors.expense,
          behavior: SnackBarBehavior.floating,
          duration: Duration(seconds: 3),
        ),
      );
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginPage()),
        (route) => false,
      );
    }
  }

  void _confirmLogout() {
    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: cardColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: Text(
            'Keluar dari akun?',
            style: TextStyle(color: primaryText, fontWeight: FontWeight.w800),
          ),
          content: Text(
            'Kamu akan keluar dari akun FinChat di perangkat ini.',
            style: TextStyle(color: secondaryText),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(
                'Batal',
                style: TextStyle(
                  color: secondaryText,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            TextButton(
              onPressed: () async {
                Navigator.pop(dialogContext);
                try {
                  await ApiService.logout();
                } catch (_) {}
                if (!mounted) return;
                Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(builder: (_) => const LoginPage()),
                  (route) => false,
                );
              },
              child: const Text(
                'Keluar',
                style: TextStyle(
                  color: Colors.redAccent,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ProfileAppFooter extends StatelessWidget {
  final Color secondaryText;

  const _ProfileAppFooter({required this.secondaryText});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.asset(
              'assets/icon/app_logo.png',
              width: 44,
              height: 44,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'FinChat v1.0.0',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: secondaryText,
              letterSpacing: 0.3,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'Sistem Pencatatan Keuangan Modern',
            style: TextStyle(
              fontSize: 10,
              color: secondaryText.withOpacity(0.7),
            ),
          ),
        ],
      ),
    );
  }
}
