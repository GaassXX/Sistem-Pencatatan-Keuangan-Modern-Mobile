import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../constants/app_colors.dart';
import '../services/api_service.dart';
import '../widgets/auth/auth_widgets.dart';
import 'home_page.dart';
import 'login_page.dart';
import 'verify_email_page.dart';

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final nameController = TextEditingController();
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  final confirmPasswordController = TextEditingController();

  final _formKey = GlobalKey<FormState>();
  final GoogleSignIn _googleSignIn = GoogleSignIn(
    scopes: const ['email', 'profile'],
    serverClientId: AuthApiService.googleWebClientId,
  );

  bool loading = false;
  bool googleLoading = false;
  bool obscurePassword = true;
  bool obscureConfirmPassword = true;

  bool get _isBusy => loading || googleLoading;

  @override
  void dispose() {
    nameController.dispose();
    emailController.dispose();
    passwordController.dispose();
    confirmPasswordController.dispose();
    super.dispose();
  }

  void showMessage(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? AppColors.expense : null,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  Future<void> register() async {
    if (_isBusy) return;
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() => loading = true);

    try {
      final result = await ApiService.register(
        name: nameController.text.trim(),
        email: emailController.text.trim(),
        password: passwordController.text,
        passwordConfirmation: confirmPasswordController.text,
      );

      if (!mounted) return;

      final targetEmail =
          result['email']?.toString().trim().isNotEmpty == true
              ? result['email'].toString().trim()
              : emailController.text.trim();

      showMessage(
        result['message']?.toString() ??
            'Kode OTP 6 digit telah dikirim ke email Anda.',
      );

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => VerifyEmailPage(
            email: targetEmail,
            initialCooldownSeconds: 60,
          ),
        ),
      );
    } catch (e) {
      showMessage(
        e.toString().replaceFirst('Exception: ', ''),
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() => loading = false);
      }
    }
  }

  Future<void> registerWithGoogle() async {
    if (_isBusy) return;

    setState(() => googleLoading = true);

    try {
      final googleUser = await _googleSignIn.signIn();
      if (googleUser == null) {
        // User membatalkan popup pemilihan akun Google -> tidak tampilkan error
        return;
      }

      final googleAuth = await googleUser.authentication;
      final idToken = googleAuth.idToken;
      if (idToken == null || idToken.isEmpty) {
        try {
          await _googleSignIn.signOut();
        } catch (_) {}
        showMessage(
          'Gagal mendapatkan token autentikasi dari Google. Pastikan Web Client ID dan konfigurasi Google Sign-In sudah benar.',
          isError: true,
        );
        return;
      }

      await ApiService.loginWithGoogle(idToken);

      if (!mounted) return;

      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const HomePage()),
        (route) => false,
      );
    } catch (e) {
      try {
        await _googleSignIn.signOut();
      } catch (_) {}
      showMessage(
        e.toString().replaceFirst('Exception: ', ''),
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() => googleLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? AppColors.bgDark : const Color(0xFFF8FAFC);
    final cardBg = isDark ? AppColors.surfaceDark : Colors.white;
    final textColor = isDark ? AppColors.textDarkPrimary : AppColors.textPrimary;
    final subTextColor =
        isDark ? AppColors.textDarkSecondary : AppColors.textSecondary;
    const brandColor = Color(0xFF5B4DFF);

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: Padding(
          padding: const EdgeInsets.only(left: 16, top: 8, bottom: 8),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => Navigator.pop(context),
            child: Container(
              decoration: BoxDecoration(
                color: isDark ? AppColors.surfaceDarkHigh : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.arrow_back_ios_new_rounded,
                size: 16,
                color: textColor,
              ),
            ),
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── 1. Header Identitas FinChat ───────────────────
                const FinChatBrandLogo(
                  iconSize: 48,
                  isVertical: false,
                  showSubtitle: true,
                ),
                const SizedBox(height: 18),

                Text(
                  'Buat Akun Baru',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                    color: textColor,
                    letterSpacing: -0.4,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Daftar untuk mengontrol keuangan harian, batasan anggaran, dan tracking utang-piutang.',
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.45,
                    color: subTextColor,
                  ),
                ),

                const SizedBox(height: 24),

                // ── 2. Card Formulir Pendaftaran ─────────────────
                Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: isDark ? AppColors.borderDark : AppColors.borderLight,
                      width: 1.2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(isDark ? 0.2 : 0.04),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      // Nama Lengkap
                      AuthInput(
                        label: 'Nama Lengkap',
                        hint: 'Contoh: Rizqi Ramadhan',
                        icon: Icons.person_outline_rounded,
                        controller: nameController,
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Nama lengkap wajib diisi';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),

                      // Email
                      AuthInput(
                        label: 'Email',
                        hint: 'nama@email.com',
                        icon: Icons.mail_outline_rounded,
                        controller: emailController,
                        keyboardType: TextInputType.emailAddress,
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Email wajib diisi';
                          }
                          if (!value.contains('@') || !value.contains('.')) {
                            return 'Format email tidak valid';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),

                      // Password
                      AuthInput(
                        label: 'Password',
                        hint: 'Minimal 8 karakter',
                        icon: Icons.lock_outline_rounded,
                        controller: passwordController,
                        obscureText: obscurePassword,
                        suffixIcon: IconButton(
                          onPressed: () =>
                              setState(() => obscurePassword = !obscurePassword),
                          icon: Icon(
                            obscurePassword
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                            size: 20,
                            color: subTextColor,
                          ),
                        ),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Password wajib diisi';
                          }
                          if (value.length < 8) {
                            return 'Password minimal 8 karakter';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),

                      // Konfirmasi Password
                      AuthInput(
                        label: 'Konfirmasi Password',
                        hint: 'Ulangi password',
                        icon: Icons.lock_reset_rounded,
                        controller: confirmPasswordController,
                        obscureText: obscureConfirmPassword,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) => register(),
                        suffixIcon: IconButton(
                          onPressed: () => setState(() =>
                              obscureConfirmPassword = !obscureConfirmPassword),
                          icon: Icon(
                            obscureConfirmPassword
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                            size: 20,
                            color: subTextColor,
                          ),
                        ),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Konfirmasi password wajib diisi';
                          }
                          if (value != passwordController.text) {
                            return 'Konfirmasi password tidak cocok';
                          }
                          return null;
                        },
                      ),

                      const SizedBox(height: 22),

                      // Tombol Buat Akun
                      AuthButton(
                        text: 'Daftar Sekarang',
                        loading: loading,
                        onPressed: _isBusy ? null : register,
                      ),
                      const SizedBox(height: 16),
                      const AuthOrDivider(),
                      const SizedBox(height: 16),
                      GoogleAuthButton(
                        text: 'Daftar dengan Google',
                        loading: googleLoading,
                        enabled: !_isBusy,
                        onPressed: registerWithGoogle,
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 24),

                // ── 3. Footer: Sudah Punya Akun ──────────────────
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'Sudah memiliki akun? ',
                      style: TextStyle(color: subTextColor, fontSize: 13.5),
                    ),
                    GestureDetector(
                      onTap: _isBusy
                          ? null
                          : () {
                              Navigator.pushReplacement(
                                context,
                                MaterialPageRoute(
                                    builder: (_) => const LoginPage()),
                              );
                            },
                      child: const Text(
                        'Masuk ke Akun',
                        style: TextStyle(
                          color: brandColor,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
