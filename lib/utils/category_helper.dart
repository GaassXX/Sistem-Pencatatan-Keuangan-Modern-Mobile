/// Helper untuk kategori transaksi: nama, icon, warna.
library;

import 'package:flutter/material.dart';
import '../services/currency_service.dart';

double amountValue(dynamic value) {
  if (value is num) return value.toDouble();
  return double.tryParse(value?.toString() ?? '0') ?? 0;
}

String formatRupiahTx(dynamic value) {
  return CurrencyService.format(value);
}

String formatShortRupiah(dynamic value) {
  return CurrencyService.formatShort(value);
}

String categoryName(dynamic item) {
  final category = item['category'];
  if (category is Map) return category['name']?.toString() ?? 'Lainnya';
  if (category == null) return 'Lainnya';
  final value = category.toString();
  if (value.isEmpty || value == '-') return 'Lainnya';
  return value;
}

IconData categoryIconFromName(
  String? iconName, {
  String? fallbackCategoryName,
}) {
  switch (iconName?.trim().toLowerCase()) {
    case 'category':
      return Icons.category_rounded;
    case 'restaurant':
      return Icons.restaurant_rounded;
    case 'directions_car':
      return Icons.directions_car_rounded;
    case 'shopping_cart':
      return Icons.shopping_cart_rounded;
    case 'receipt':
      return Icons.receipt_rounded;
    case 'receipt_long':
      return Icons.receipt_long_rounded;
    case 'school':
      return Icons.school_rounded;
    case 'movie':
      return Icons.movie_rounded;
    case 'medical_services':
      return Icons.medical_services_rounded;
    case 'payments':
    case 'cash':
      return Icons.payments_rounded;
    case 'trending_up':
      return Icons.trending_up_rounded;
    case 'card_giftcard':
      return Icons.card_giftcard_rounded;
    case 'home':
      return Icons.home_rounded;
    case 'volunteer_activism':
      return Icons.volunteer_activism_rounded;
    case 'more_horiz':
      return Icons.more_horiz_rounded;
    case 'tune':
      return Icons.tune_rounded;
    case 'assignment_turned_in':
      return Icons.assignment_turned_in_rounded;
    case 'call_received':
      return Icons.call_received_rounded;
    case 'local_cafe':
      return Icons.local_cafe_rounded;
    case 'local_gas_station':
      return Icons.local_gas_station_rounded;
    case 'shopping_bag':
      return Icons.shopping_bag_rounded;
    case 'health_and_safety':
      return Icons.health_and_safety_rounded;
    case 'account_balance_wallet':
      return Icons.account_balance_wallet_rounded;
    case 'star':
      return Icons.star_rounded;
    case 'sync_alt':
      return Icons.sync_alt_rounded;
    default:
      if (fallbackCategoryName != null && fallbackCategoryName.isNotEmpty) {
        return categoryIcon(fallbackCategoryName);
      }
      return Icons.category_rounded;
  }
}

Color categoryColorFromHex(
  String? hexColor, {
  String? fallbackCategoryName,
}) {
  final raw = hexColor?.trim() ?? '';
  if (raw.isNotEmpty) {
    final cleaned = raw.replaceFirst('#', '');
    if (cleaned.length == 6 || cleaned.length == 8) {
      final value = int.tryParse(
        cleaned.length == 6 ? 'FF$cleaned' : cleaned,
        radix: 16,
      );
      if (value != null) {
        return Color(value);
      }
    }
  }
  if (fallbackCategoryName != null && fallbackCategoryName.isNotEmpty) {
    return categoryColor(fallbackCategoryName);
  }
  return const Color(0xFF4F46E5);
}

IconData categoryIconForItem(dynamic item) {
  if (item is Map) {
    final catMap = item['category'] is Map ? item['category'] as Map : null;
    final iconName = item['category_icon']?.toString() ??
        catMap?['icon']?.toString() ??
        item['icon']?.toString();
    final name = categoryName(item);
    return categoryIconFromName(iconName, fallbackCategoryName: name);
  }
  return categoryIcon(item?.toString() ?? '');
}

Color categoryColorForItem(dynamic item) {
  if (item is Map) {
    final catMap = item['category'] is Map ? item['category'] as Map : null;
    final hex = item['category_color']?.toString() ??
        catMap?['color']?.toString() ??
        item['color']?.toString();
    final name = categoryName(item);
    return categoryColorFromHex(hex, fallbackCategoryName: name);
  }
  return categoryColor(item?.toString() ?? '');
}

IconData categoryIcon(String category) {
  final v = category.toLowerCase();
  if (v.contains('makan') || v.contains('food') || v.contains('kuliner')) return Icons.restaurant_outlined;
  if (v.contains('transport') || v.contains('kendaraan') || v.contains('bensin')) return Icons.local_gas_station_outlined;
  if (v.contains('gaji') || v.contains('bonus') || v.contains('pendapatan')) return Icons.payments_outlined;
  if (v.contains('belanja') || v.contains('shopping')) return Icons.shopping_bag_outlined;
  if (v.contains('invest')) return Icons.trending_up_outlined;
  if (v.contains('tagihan') || v.contains('listrik') || v.contains('internet')) return Icons.receipt_long_outlined;
  if (v.contains('hiburan')) return Icons.movie_outlined;
  if (v.contains('kesehatan')) return Icons.health_and_safety_outlined;
  if (v.contains('pendidikan') || v.contains('sekolah') || v.contains('kuliah')) return Icons.school_outlined;
  if (v.contains('jajan') || v.contains('snack') || v.contains('camilan')) return Icons.local_cafe_outlined;
  return Icons.account_balance_wallet_outlined;
}

/// Warna utama per kategori — digunakan untuk icon, progress bar, strip, dan badge %.
Color categoryColor(String category) {
  final v = category.toLowerCase();
  if (v.contains('makan') || v.contains('food') || v.contains('kuliner')) return const Color(0xFFF59E0B); // Amber
  if (v.contains('transport') || v.contains('kendaraan') || v.contains('bensin')) return const Color(0xFF3B82F6); // Blue
  if (v.contains('gaji') || v.contains('bonus') || v.contains('pendapatan')) return const Color(0xFF10B981); // Emerald
  if (v.contains('belanja') || v.contains('shopping')) return const Color(0xFF8B5CF6); // Purple
  if (v.contains('invest')) return const Color(0xFF06B6D4); // Cyan
  if (v.contains('tagihan') || v.contains('listrik') || v.contains('internet')) return const Color(0xFF0EA5E9); // Sky Blue
  if (v.contains('hiburan')) return const Color(0xFFEC4899); // Pink
  if (v.contains('kesehatan')) return const Color(0xFFEF4444); // Red
  if (v.contains('pendidikan') || v.contains('sekolah') || v.contains('kuliah')) return const Color(0xFF6366F1); // Indigo
  if (v.contains('jajan') || v.contains('snack') || v.contains('camilan')) return const Color(0xFFFF7849); // Orange
  return const Color(0xFF64748B); // Slate default
}

/// Warna background icon — pastel ringan dari warna utama kategori.
Color categoryBackground(String category) {
  return categoryColor(category).withOpacity(0.12);
}

/// Warna icon — sama dengan warna utama kategori.
Color categoryIconColor(String category) {
  return categoryColor(category);
}

String paymentMethodName(dynamic source) {
  final val = source?.toString().toLowerCase().trim();
  switch (val) {
    case 'cash':
    case 'tunai':
      return 'Tunai';
    case 'emoney':
    case 'e-wallet':
    case 'ewallet':
      return 'E-Wallet';
    case 'bank':
    case 'transfer bank':
    case 'mbanking':
      return 'Bank / M-Banking';
    case 'other':
    case 'lainnya':
      return 'Lainnya';
    default:
      return source?.toString() ?? '-';
  }
}

String paymentMethodShort(dynamic source) {
  final val = source?.toString().toLowerCase().trim();
  switch (val) {
    case 'cash':
    case 'tunai':
      return 'TUNAI';
    case 'emoney':
    case 'e-wallet':
    case 'ewallet':
      return 'E-MONEY';
    case 'bank':
    case 'transfer bank':
      return 'BANK';
    case 'mbanking':
      return 'M-BANKING';
    case 'other':
    case 'lainnya':
      return 'LAINNYA';
    default:
      return '';
  }
}
