import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';

import '../constants/app_colors.dart';
import '../services/api_service.dart';
import '../services/notification_service.dart';
import 'home_page.dart';
import 'login_page.dart';

class SplashPage extends StatefulWidget {
  const SplashPage({super.key});

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage>
    with SingleTickerProviderStateMixin {
  static const double _logoSize = 104;
  static const int _logoCacheSize = 312;
  static const BorderRadius _logoBorderRadius = BorderRadius.all(
    Radius.circular(25),
  );

  static const SystemUiOverlayStyle _lightOverlayStyle = SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
    statusBarBrightness: Brightness.light,
    systemStatusBarContrastEnforced: false,
    systemNavigationBarColor: AppColors.bgLight,
    systemNavigationBarIconBrightness: Brightness.dark,
    systemNavigationBarDividerColor: Colors.transparent,
    systemNavigationBarContrastEnforced: false,
  );

  static const SystemUiOverlayStyle _darkOverlayStyle = SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    statusBarBrightness: Brightness.dark,
    systemStatusBarContrastEnforced: false,
    systemNavigationBarColor: AppColors.bgDark,
    systemNavigationBarIconBrightness: Brightness.light,
    systemNavigationBarDividerColor: Colors.transparent,
    systemNavigationBarContrastEnforced: false,
  );

  static const BoxDecoration _lightLogoDecoration = BoxDecoration(
    borderRadius: _logoBorderRadius,
    boxShadow: [
      BoxShadow(
        color: Color(0x337417F6), // AppColors.brandPurple ~20%
        blurRadius: 12,
        offset: Offset(0, 6),
      ),
    ],
  );

  static const BoxDecoration _darkLogoDecoration = BoxDecoration(
    borderRadius: _logoBorderRadius,
    boxShadow: [
      BoxShadow(
        color: Color(0x477417F6), // AppColors.brandPurple ~28%
        blurRadius: 12,
        offset: Offset(0, 6),
      ),
    ],
  );

  late final AnimationController _controller;
  late final Animation<double> _scaleAnimation;
  late final Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );

    _scaleAnimation = Tween<double>(begin: 0.8, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutBack),
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeIn),
    );

    _controller.forward();

    // Hapus native splash screen begitu widget Flutter pertama siap
    WidgetsBinding.instance.addPostFrameCallback((_) {
      FlutterNativeSplash.remove();
      _handleStartup();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _handleStartup() async {
    // Jalankan minimum delay dan pengecekan sesi secara paralel
    final results = await Future.wait([
      Future.delayed(const Duration(milliseconds: 1400)),
      ApiService.checkSession(),
    ]);

    final bool isLoggedIn = results[1] as bool;

    // Jika sudah login, cek & reschedule notifikasi pengingat harian
    if (isLoggedIn) {
      NotificationService.checkAndReschedule(); // fire-and-forget
    }

    if (!mounted) return;

    // Transisi halus ke halaman target
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) =>
            isLoggedIn ? const HomePage() : const LoginPage(),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(opacity: animation, child: child);
        },
        transitionDuration: const Duration(milliseconds: 400),
      ),
    );
  }

  static Widget _buildLogoError(
    BuildContext context,
    Object error,
    StackTrace? stackTrace,
  ) {
    return const ColoredBox(
      color: AppColors.brandPurple,
      child: Center(
        child: Icon(
          Icons.account_balance_wallet_rounded,
          color: Colors.white,
          size: 48,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final backgroundColor = isDark ? AppColors.bgDark : AppColors.bgLight;
    final overlayStyle = isDark ? _darkOverlayStyle : _lightOverlayStyle;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle,
      child: Scaffold(
        backgroundColor: backgroundColor,
        body: SafeArea(
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Spacer(flex: 3),

                // Animated Logo (tampilkan aset langsung tanpa kotak ungu ganda)
                ScaleTransition(
                  scale: _scaleAnimation,
                  child: FadeTransition(
                    opacity: _fadeAnimation,
                    child: Container(
                      width: _logoSize,
                      height: _logoSize,
                      decoration: isDark
                          ? _darkLogoDecoration
                          : _lightLogoDecoration,
                      child: ClipRRect(
                        borderRadius: _logoBorderRadius,
                        child: Image.asset(
                          'assets/icon/app_logo.png',
                          width: _logoSize,
                          height: _logoSize,
                          cacheWidth: _logoCacheSize,
                          cacheHeight: _logoCacheSize,
                          fit: BoxFit.cover,
                          errorBuilder: _buildLogoError,
                        ),
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 24),

                // Animated App Title & Subtitle
                FadeTransition(
                  opacity: _fadeAnimation,
                  child: Column(
                    children: [
                      Text(
                        'FinChat',
                        style: TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.5,
                          color: isDark
                              ? AppColors.textDarkPrimary
                              : AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Smart Financial Assistant',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: isDark
                              ? AppColors.textDarkSecondary
                              : AppColors.textSecondary,
                          letterSpacing: 0.2,
                        ),
                      ),
                    ],
                  ),
                ),

                const Spacer(flex: 2),

                // Subtle Loading Indicator
                FadeTransition(
                  opacity: _fadeAnimation,
                  child: SizedBox(
                    width: 28,
                    height: 28,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        isDark
                            ? AppColors.brandPurpleLight
                            : AppColors.brandPurple,
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                FadeTransition(
                  opacity: _fadeAnimation,
                  child: Text(
                    'Memuat sesi Anda...',
                    style: TextStyle(
                      fontSize: 12,
                      color: isDark
                          ? AppColors.textDarkSecondary.withOpacity(0.8)
                          : AppColors.textSecondary.withOpacity(0.8),
                    ),
                  ),
                ),

                const Spacer(flex: 1),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
