import 'package:flutter/material.dart';

class ExpenseCategory {
  final String id;
  final String name;
  final String emoji;
  final IconData icon;
  final Color color;

  const ExpenseCategory({
    required this.id,
    required this.name,
    required this.emoji,
    required this.icon,
    required this.color,
  });

  static const List<ExpenseCategory> predefined = [
    ExpenseCategory(
      id: 'food',
      name: 'Food & Dining',
      emoji: '🍔',
      icon: Icons.restaurant_rounded,
      color: Color(0xFFF97316), // Orange
    ),
    ExpenseCategory(
      id: 'fuel',
      name: 'Fuel & Travel',
      emoji: '⛽',
      icon: Icons.local_gas_station_rounded,
      color: Color(0xFF06B6D4), // Cyan
    ),
    ExpenseCategory(
      id: 'rent',
      name: 'Rent & Living',
      emoji: '🏠',
      icon: Icons.home_rounded,
      color: Color(0xFF8B5CF6), // Purple
    ),
    ExpenseCategory(
      id: 'entertainment',
      name: 'Entertainment',
      emoji: '🍿',
      icon: Icons.movie_rounded,
      color: Color(0xFFEC4899), // Pink
    ),
    ExpenseCategory(
      id: 'shopping',
      name: 'Shopping',
      emoji: '🛍️',
      icon: Icons.shopping_bag_rounded,
      color: Color(0xFFEAB308), // Yellow
    ),
    ExpenseCategory(
      id: 'study',
      name: 'Study & Work',
      emoji: '📚',
      icon: Icons.school_rounded,
      color: Color(0xFF3B82F6), // Blue
    ),
    ExpenseCategory(
      id: 'bills',
      name: 'Bills & Utilities',
      emoji: '💡',
      icon: Icons.bolt_rounded,
      color: Color(0xFF10B981), // Emerald
    ),
    ExpenseCategory(
      id: 'health',
      name: 'Health & Medical',
      emoji: '💊',
      icon: Icons.medical_services_rounded,
      color: Color(0xFFEF4444), // Red
    ),
    ExpenseCategory(
      id: 'general',
      name: 'General / Others',
      emoji: '📦',
      icon: Icons.category_rounded,
      color: Color(0xFF9CA3AF), // Neutral Gray
    ),
  ];

  static const ExpenseCategory uncategorized = ExpenseCategory(
    id: 'uncategorized',
    name: 'Uncategorized',
    emoji: '',
    icon: Icons.label_off_rounded,
    color: Color(0xFFFCA5A5), // Lighter soft red line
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
    return ExpenseCategory(
      id: nameOrId.trim(),
      name: nameOrId.trim(),
      emoji: '🏷️',
      icon: Icons.label_rounded,
      color: const Color(0xFF64748B),
    );
  }
}
