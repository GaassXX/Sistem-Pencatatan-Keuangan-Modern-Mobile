import 'package:flutter/material.dart';

import 'category_helper.dart';

class SavingCategoryOption {
  final IconData icon;
  final String label;
  final String value;

  const SavingCategoryOption({
    required this.icon,
    required this.label,
    required this.value,
  });
}

class SavingHelper {
  static const List<SavingCategoryOption> categories = [
    SavingCategoryOption(
      icon: Icons.savings_rounded,
      label: 'Umum',
      value: 'umum',
    ),
    SavingCategoryOption(
      icon: Icons.laptop_mac_rounded,
      label: 'Gadget',
      value: 'gadget',
    ),
    SavingCategoryOption(
      icon: Icons.flight_takeoff_rounded,
      label: 'Liburan',
      value: 'liburan',
    ),
    SavingCategoryOption(
      icon: Icons.directions_car_rounded,
      label: 'Kendaraan',
      value: 'kendaraan',
    ),
    SavingCategoryOption(
      icon: Icons.home_rounded,
      label: 'Properti',
      value: 'properti',
    ),
    SavingCategoryOption(
      icon: Icons.school_rounded,
      label: 'Pendidikan',
      value: 'pendidikan',
    ),
    SavingCategoryOption(
      icon: Icons.favorite_rounded,
      label: 'Menikah',
      value: 'menikah',
    ),
    SavingCategoryOption(
      icon: Icons.health_and_safety_rounded,
      label: 'Darurat',
      value: 'darurat',
    ),
  ];

  static const List<double> quickDepositAmounts = [
    50000.0,
    100000.0,
    250000.0,
    500000.0,
  ];

  static IconData iconForSaving(dynamic s) {
    final name = ((s['name'] ?? '') + (s['category'] ?? '')).toLowerCase();
    if (name.contains('laptop') ||
        name.contains('komputer') ||
        name.contains('pc') ||
        name.contains('gadget') ||
        name.contains('hp') ||
        name.contains('phone')) {
      return Icons.laptop_mac_rounded;
    }
    if (name.contains('liburan') ||
        name.contains('travel') ||
        name.contains('wisata') ||
        name.contains('jalan')) {
      return Icons.flight_takeoff_rounded;
    }
    if (name.contains('motor') ||
        name.contains('mobil') ||
        name.contains('kendaraan')) {
      return Icons.directions_car_rounded;
    }
    if (name.contains('rumah') ||
        name.contains('properti') ||
        name.contains('tanah')) {
      return Icons.home_rounded;
    }
    if (name.contains('nikah') ||
        name.contains('menikah') ||
        name.contains('pernikahan') ||
        name.contains('wedding')) {
      return Icons.favorite_rounded;
    }
    if (name.contains('darurat') || name.contains('emergency')) {
      return Icons.health_and_safety_rounded;
    }
    if (name.contains('pendidikan') ||
        name.contains('kuliah') ||
        name.contains('sekolah') ||
        name.contains('kursus')) {
      return Icons.school_rounded;
    }
    if (name.contains('investasi') ||
        name.contains('saham') ||
        name.contains('reksa')) {
      return Icons.trending_up_rounded;
    }
    return Icons.savings_rounded;
  }

  static String daysLabel(dynamic s, {DateTime? now}) {
    final td = s['target_date'];
    if (td == null || td.toString().isEmpty) return '';
    try {
      final date = DateTime.parse(td.toString());
      final current = now ?? DateTime.now();
      final diff =
          date.difference(DateTime(current.year, current.month, current.day)).inDays;
      if (diff < 0) return 'Melewati deadline';
      if (diff == 0) return 'Deadline hari ini!';
      if (diff == 1) return 'Besok deadline';
      return '$diff hari lagi';
    } catch (_) {
      return '';
    }
  }

  static double totalCollected(List<dynamic> savings) =>
      savings.fold(0.0, (sum, s) => sum + amountValue(s['current_amount']));

  static double totalTarget(List<dynamic> savings) =>
      savings.fold(0.0, (sum, s) => sum + amountValue(s['target_amount']));

  static double overallProgress(List<dynamic> savings) {
    final target = totalTarget(savings);
    if (target <= 0) return 0.0;
    return (totalCollected(savings) / target).clamp(0.0, 1.0);
  }

  static int activeCount(List<dynamic> savings) =>
      savings.where((s) => (s['status'] ?? '') == 'active').length;

  static int completedCount(List<dynamic> savings) =>
      savings.where((s) => (s['status'] ?? '') == 'completed').length;

  static List<dynamic> filterByTab(List<dynamic> savings, int filterIndex) {
    if (filterIndex == 1) {
      return savings.where((s) => (s['status'] ?? '') == 'active').toList();
    }
    if (filterIndex == 2) {
      return savings.where((s) => (s['status'] ?? '') == 'completed').toList();
    }
    return savings;
  }
}
