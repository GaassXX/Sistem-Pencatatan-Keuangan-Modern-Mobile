import 'dart:io';

import 'api/api_client.dart';
import 'api/auth_api_service.dart';
import 'api/budget_api_service.dart';
import 'api/category_api_service.dart';
import 'api/chat_bot_api_service.dart';
import 'api/dashboard_api_service.dart';
import 'api/debt_api_service.dart';
import 'api/report_api_service.dart';
import 'api/saving_api_service.dart';
import 'api/transaction_api_service.dart';
import 'api/wallet_api_service.dart';

export 'api/api_client.dart';
export 'api/auth_api_service.dart';
export 'api/budget_api_service.dart';
export 'api/category_api_service.dart';
export 'api/chat_bot_api_service.dart';
export 'api/dashboard_api_service.dart';
export 'api/debt_api_service.dart';
export 'api/report_api_service.dart';
export 'api/saving_api_service.dart';
export 'api/transaction_api_service.dart';
export 'api/wallet_api_service.dart';

/// Backward-compatible Facade yang mendelegasikan seluruh pemanggilan API
/// ke 10 layanan domain di `lib/services/api/`.
class ApiService {
  static const String baseUrl = ApiClient.baseUrl;

  static String? get token => ApiClient.token;
  static set token(String? value) => ApiClient.token = value;

  // ── Token & Session ───────────────────────────────────────
  static Future<void> saveToken(String newToken) =>
      ApiClient.saveToken(newToken);
  static Future<String?> loadToken() => ApiClient.loadToken();
  static Future<void> clearToken() => ApiClient.clearToken();
  static Future<bool> checkSession() => AuthApiService.checkSession();

  // ── Auth & Profile ────────────────────────────────────────
  static Future<Map<String, dynamic>> register({
    required String name,
    required String email,
    required String password,
    required String passwordConfirmation,
  }) =>
      AuthApiService.register(
        name: name,
        email: email,
        password: password,
        passwordConfirmation: passwordConfirmation,
      );

  static Future<Map<String, dynamic>> login(String email, String password) =>
      AuthApiService.login(email, password);

  static Future<Map<String, dynamic>> verifyEmail(
    String email,
    String code,
  ) =>
      AuthApiService.verifyEmail(email, code);

  static Future<Map<String, dynamic>> resendOtp(
    String email,
    String purpose,
  ) =>
      AuthApiService.resendOtp(email, purpose);

  static Future<Map<String, dynamic>> forgotPassword(String email) =>
      AuthApiService.forgotPassword(email);

  static Future<Map<String, dynamic>> resetPassword(
    String email,
    String code,
    String newPassword,
  ) =>
      AuthApiService.resetPassword(email, code, newPassword);

  static Future<Map<String, dynamic>> loginWithGoogle(String idToken) =>
      AuthApiService.loginWithGoogle(idToken);

  static Future<Map<String, dynamic>> getProfile() =>
      AuthApiService.getProfile();

  static Future<Map<String, dynamic>> updateProfile({
    required String name,
    required String email,
    String? emailOtp,
  }) =>
      AuthApiService.updateProfile(
        name: name,
        email: email,
        emailOtp: emailOtp,
      );

  static Future<Map<String, dynamic>> requestEmailChangeOtp(String newEmail) =>
      AuthApiService.requestEmailChangeOtp(newEmail);

  static Future<Map<String, dynamic>> changePassword({
    required String currentPassword,
    required String newPassword,
    required String newPasswordConfirmation,
  }) =>
      AuthApiService.changePassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
        newPasswordConfirmation: newPasswordConfirmation,
      );

  static String getFullAvatarUrl(String? avatarUrl) =>
      AuthApiService.getFullAvatarUrl(avatarUrl);

  static Future<Map<String, dynamic>> uploadAvatar(File imageFile) =>
      AuthApiService.uploadAvatar(imageFile);

  static Future<Map<String, dynamic>> deleteAvatar() =>
      AuthApiService.deleteAvatar();

  static Future<Map<String, dynamic>> deleteAccount({
    String? password,
    required String confirmText,
  }) =>
      AuthApiService.deleteAccount(
        password: password,
        confirmText: confirmText,
      );

  static Future<void> logout() => AuthApiService.logout();

  // ── Dashboard ─────────────────────────────────────────────
  static Future<Map<String, dynamic>> getDashboardStats() =>
      DashboardApiService.getDashboardStats();

  static Future<Map<String, dynamic>> getDashboardChart() =>
      DashboardApiService.getDashboardChart();

  static Future<Map<String, dynamic>> fetchDashboardViaGraphql() =>
      DashboardApiService.fetchDashboardViaGraphql();

  // ── Transactions ──────────────────────────────────────────
  static Future<bool> hasTransactionToday() =>
      TransactionApiService.hasTransactionToday();

  static Future<List<dynamic>> getTransactionsFiltered({
    String? type,
    String? source,
    String? dateFrom,
    String? dateTo,
  }) =>
      TransactionApiService.getTransactionsFiltered(
        type: type,
        source: source,
        dateFrom: dateFrom,
        dateTo: dateTo,
      );

  static Future<List<dynamic>> getTransactions() =>
      TransactionApiService.getTransactions();

  static Future<Map<String, dynamic>> getTransactionDetail(dynamic id) =>
      TransactionApiService.getTransactionDetail(id);

  static Future<Map<String, dynamic>> createTransaction({
    required String type,
    required double amount,
    required String description,
    required int categoryId,
    String? source,
    int? walletId,
    String? date,
  }) =>
      TransactionApiService.createTransaction(
        type: type,
        amount: amount,
        description: description,
        categoryId: categoryId,
        source: source,
        walletId: walletId,
        date: date,
      );

  static Future<Map<String, dynamic>> updateTransaction(
    dynamic id, {
    required String type,
    required double amount,
    required String description,
    required int categoryId,
    String? source,
    int? walletId,
    String? date,
  }) =>
      TransactionApiService.updateTransaction(
        id,
        type: type,
        amount: amount,
        description: description,
        categoryId: categoryId,
        source: source,
        walletId: walletId,
        date: date,
      );

  static Future<void> deleteTransaction(dynamic id) =>
      TransactionApiService.deleteTransaction(id);

  // ── Categories ────────────────────────────────────────────
  static Future<List<dynamic>> getCategories(String type) =>
      CategoryApiService.getCategories(type);

  static Future<Map<String, dynamic>> createCategory({
    required String name,
    required String type,
    String? icon,
    String? color,
  }) =>
      CategoryApiService.createCategory(
        name: name,
        type: type,
        icon: icon,
        color: color,
      );

  static Future<Map<String, dynamic>> updateCategory(
    int id, {
    required String name,
    required String type,
    String? icon,
    String? color,
  }) =>
      CategoryApiService.updateCategory(
        id,
        name: name,
        type: type,
        icon: icon,
        color: color,
      );

  static Future<void> deleteCategory(int id) =>
      CategoryApiService.deleteCategory(id);

  // ── Budgets ───────────────────────────────────────────────
  static Future<Map<String, dynamic>> getBudgets() =>
      BudgetApiService.getBudgets();

  static Future<Map<String, dynamic>> setBudget({
    required int categoryId,
    required double limitAmount,
    String period = 'monthly',
  }) =>
      BudgetApiService.setBudget(
        categoryId: categoryId,
        limitAmount: limitAmount,
        period: period,
      );

  static Future<void> deleteBudget(int id) => BudgetApiService.deleteBudget(id);

  // ── Savings ───────────────────────────────────────────────
  static Future<List<dynamic>> getSavings() => SavingApiService.getSavings();

  static Future<Map<String, dynamic>> getSavingDetail(int id) =>
      SavingApiService.getSavingDetail(id);

  static Future<Map<String, dynamic>> createSaving({
    required String name,
    required double targetAmount,
    String? category,
    String? targetDate,
    String? description,
  }) =>
      SavingApiService.createSaving(
        name: name,
        targetAmount: targetAmount,
        category: category,
        targetDate: targetDate,
        description: description,
      );

  static Future<void> addSavingDeposit({
    required int savingId,
    required double amount,
    required String date,
    int? walletId,
    String? note,
  }) =>
      SavingApiService.addSavingDeposit(
        savingId: savingId,
        amount: amount,
        date: date,
        walletId: walletId,
        note: note,
      );

  static Future<void> deleteSaving(int id) => SavingApiService.deleteSaving(id);

  static Future<List<dynamic>> getSavingDeposits(int savingId) =>
      SavingApiService.getSavingDeposits(savingId);

  // ── Chat Bot ──────────────────────────────────────────────
  static Future<Map<String, dynamic>> sendChatMessage(String message) =>
      ChatBotApiService.sendChatMessage(message);

  static Future<Map<String, dynamic>> scanReceipt(File imageFile) =>
      ChatBotApiService.scanReceipt(imageFile);

  // ── Debts (Utang & Piutang) ───────────────────────────────
  static Future<Map<String, dynamic>> getDebts({
    String? type,
    String? status,
  }) =>
      DebtApiService.getDebts(type: type, status: status);

  static Future<Map<String, dynamic>> createDebt({
    required String type,
    required String personName,
    required double amount,
    String? dueDate,
    String? description,
    String? date,
  }) =>
      DebtApiService.createDebt(
        type: type,
        personName: personName,
        amount: amount,
        dueDate: dueDate,
        description: description,
        date: date,
      );

  static Future<Map<String, dynamic>> payDebt(
    int id, {
    double? amount,
    int? walletId,
    String? source,
    String? date,
    String? description,
  }) =>
      DebtApiService.payDebt(
        id,
        amount: amount,
        walletId: walletId,
        source: source,
        date: date,
        description: description,
      );

  static Future<void> deleteDebt(int id) => DebtApiService.deleteDebt(id);

  // ── Reports ───────────────────────────────────────────────
  static Future<File> downloadReport({
    required int year,
    int? month,
    required String format,
  }) =>
      ReportApiService.downloadReport(year: year, month: month, format: format);

  // ── Wallets ───────────────────────────────────────────────
  static Future<Map<String, dynamic>> getWallets({
    bool includeArchived = false,
  }) =>
      WalletApiService.getWallets(includeArchived: includeArchived);

  static Future<Map<String, dynamic>> createWallet({
    required String name,
    required String type,
    double initialBalance = 0,
    String? color,
    String? icon,
  }) =>
      WalletApiService.createWallet(
        name: name,
        type: type,
        initialBalance: initialBalance,
        color: color,
        icon: icon,
      );

  static Future<Map<String, dynamic>> updateWallet(
    int id, {
    required String name,
    required String type,
    String? color,
    String? icon,
  }) =>
      WalletApiService.updateWallet(
        id,
        name: name,
        type: type,
        color: color,
        icon: icon,
      );

  static Future<Map<String, dynamic>> archiveWallet(
    int id, {
    int? transferToWalletId,
  }) =>
      WalletApiService.archiveWallet(
        id,
        transferToWalletId: transferToWalletId,
      );

  static Future<Map<String, dynamic>> transferWallet({
    required int fromWalletId,
    required int toWalletId,
    required double amount,
    double adminFee = 0,
    bool allowNegative = false,
    String? notes,
    DateTime? date,
  }) =>
      WalletApiService.transferWallet(
        fromWalletId: fromWalletId,
        toWalletId: toWalletId,
        amount: amount,
        adminFee: adminFee,
        allowNegative: allowNegative,
        notes: notes,
        date: date,
      );

  static Future<Map<String, dynamic>> adjustWalletBalance(
    int id,
    double newBalance, {
    String? notes,
  }) =>
      WalletApiService.adjustWalletBalance(id, newBalance, notes: notes);

  static Future<Map<String, dynamic>> getWalletTransactions(int id) =>
      WalletApiService.getWalletTransactions(id);
}
