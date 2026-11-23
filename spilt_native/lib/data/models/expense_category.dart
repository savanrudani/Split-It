import 'package:flutter/material.dart';

class ExpenseCategory {
  final String id;
  final String name;
  final String emoji;
  final IconData icon;
  final Color color;
  final String assetPath;
  final String lightAssetPath;

  const ExpenseCategory({
    required this.id,
    required this.name,
    required this.emoji,
    required this.icon,
    required this.color,
    this.assetPath = 'assets/icons/categories/custom_category.png',
    this.lightAssetPath = 'assets/icons/categories/custom_category_light.png',
  });

  String getAsset(bool isDark) => isDark ? assetPath : lightAssetPath;

  static const List<ExpenseCategory> predefined = [
    ExpenseCategory(
      id: 'food',
      name: 'Food & Dining',
      emoji: '🍔',
      icon: Icons.restaurant_rounded,
      color: Color(0xFFF97316), // Orange
      assetPath: 'assets/icons/categories/Food_Dining.png',
      lightAssetPath: 'assets/icons/categories/Food_Dining_light.png',
    ),
    ExpenseCategory(
      id: 'fuel',
      name: 'Fuel & Travel',
      emoji: '⛽',
      icon: Icons.local_gas_station_rounded,
      color: Color(0xFF06B6D4), // Cyan
      assetPath: 'assets/icons/categories/Fuel_Travel.png',
      lightAssetPath: 'assets/icons/categories/Fuel_Travel_light.png',
    ),
    ExpenseCategory(
      id: 'rent',
      name: 'Rent & Living',
      emoji: '🏠',
      icon: Icons.home_rounded,
      color: Color(0xFF8B5CF6), // Purple
      assetPath: 'assets/icons/categories/Rent_Living.png',
      lightAssetPath: 'assets/icons/categories/Rent_Living_light.png',
    ),
    ExpenseCategory(
      id: 'entertainment',
      name: 'Entertainment',
      emoji: '🍿',
      icon: Icons.movie_rounded,
      color: Color(0xFFEC4899), // Pink
      assetPath: 'assets/icons/categories/Entertainment.png',
      lightAssetPath: 'assets/icons/categories/Entertainment_light.png',
    ),
    ExpenseCategory(
      id: 'shopping',
      name: 'Shopping',
      emoji: '🛍️',
      icon: Icons.shopping_bag_rounded,
      color: Color(0xFFEAB308), // Yellow
      assetPath: 'assets/icons/categories/Shopping.png',
      lightAssetPath: 'assets/icons/categories/Shopping_light.png',
    ),
    ExpenseCategory(
      id: 'study',
      name: 'Study & Work',
      emoji: '📚',
      icon: Icons.school_rounded,
      color: Color(0xFF3B82F6), // Blue
      assetPath: 'assets/icons/categories/Study_Work.png',
      lightAssetPath: 'assets/icons/categories/Study_Work_light.png',
    ),
    ExpenseCategory(
      id: 'bills',
      name: 'Bills & Utilities',
      emoji: '💡',
      icon: Icons.bolt_rounded,
      color: Color(0xFF10B981), // Emerald
      assetPath: 'assets/icons/categories/Bills_Utilities.png',
      lightAssetPath: 'assets/icons/categories/Bills_Utilities_light.png',
    ),
    ExpenseCategory(
      id: 'health',
      name: 'Health & Medical',
      emoji: '💊',
      icon: Icons.medical_services_rounded,
      color: Color(0xFFEF4444), // Red
      assetPath: 'assets/icons/categories/Health_Medical.png',
      lightAssetPath: 'assets/icons/categories/Health_Medical_light.png',
    ),
    ExpenseCategory(
      id: 'general',
      name: 'General / Others',
      emoji: '📦',
      icon: Icons.category_rounded,
      color: Color(0xFF9CA3AF), // Neutral Gray
      assetPath: 'assets/icons/categories/General_Others.png',
      lightAssetPath: 'assets/icons/categories/General_Others_light.png',
    ),
  ];

  static const ExpenseCategory uncategorized = ExpenseCategory(
    id: 'uncategorized',
    name: 'Uncategorized',
    emoji: '',
    icon: Icons.label_off_rounded,
    color: Color(0xFFFCA5A5), // Lighter soft red line
    assetPath: 'assets/icons/categories/Uncategorized.png',
    lightAssetPath: 'assets/icons/categories/Uncategorized_light.png',
  );

  static ExpenseCategory find(String? nameOrId) {
    if (nameOrId == null || nameOrId.trim().isEmpty) {
      return uncategorized;
    }
    final normalized = nameOrId.trim().toLowerCase();
    if (normalized == 'uncategorized') return uncategorized;
    for (final c in predefined) {
      if (c.id.toLowerCase() == normalized || c.name.toLowerCase() == normalized) {
        return c;
      }
    }
    // Custom category created by user
    final customName = nameOrId.trim();
    return ExpenseCategory(
      id: customName,
      name: customName,
      emoji: '🏷️',
      icon: Icons.label_rounded,
      color: customCategoryColor(customName),
      assetPath: 'assets/icons/categories/custom_category.png',
      lightAssetPath: 'assets/icons/categories/custom_category_light.png',
    );
  }

  static Color customCategoryColor(String name) {
    const palette = [
      Color(0xFF8B5CF6), // Violet
      Color(0xFF06B6D4), // Cyan
      Color(0xFF10B981), // Emerald
      Color(0xFFF59E0B), // Amber
      Color(0xFFEC4899), // Pink
      Color(0xFF3B82F6), // Blue
      Color(0xFF14B8A6), // Teal
      Color(0xFF6366F1), // Indigo
      Color(0xFFE11D48), // Rose
      Color(0xFF84CC16), // Lime
    ];
    int hash = 0;
    for (int i = 0; i < name.length; i++) {
      hash = name.codeUnitAt(i) + ((hash << 5) - hash);
    }
    return palette[hash.abs() % palette.length];
  }
}
