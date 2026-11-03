import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // Brand Accent (Red highlight used in brand text, icon accents, active indicators)
  static const Color brandRed = Color(0xFFFF2040);
  static const Color brandRedDark = Color(0xFFD91434);

  // Primary Gradient (Obsidian/monochrome - purples removed)
  static const Color gradientStart = Color(0xFF1A1A1A);
  static const Color gradientMiddle = Color(0xFF121212);
  static const Color gradientEnd = Color(0xFF050505);
  static const Color accentPurple = brandRed;

  static const LinearGradient primaryGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF222222), Color(0xFF0A0A0A)],
  );

  static const LinearGradient twoColorGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF2A2A2A), Color(0xFF141414)],
  );

  static const LinearGradient dangerGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFF3B30), Color(0xFFFF2040)],
  );

  // Backgrounds (Pure black & Pure white)
  static const Color bgLight = Color(0xFFFFFFFF);
  static const Color bgDark = Color(0xFF000000);

  // Cards
  static const Color cardLight = Color(0xFFF7F7F8);
  static const Color cardDark = Color(0xFF121212);
  static const Color cardElevatedDark = Color(0xFF1A1A1A);
  static const Color cardElevatedLight = Color(0xFFFFFFFF);

  // Muted Surfaces & Chips
  static const Color mutedLight = Color(0xFFEEEEF0);
  static const Color mutedDark = Color(0xFF1C1C1E);

  // Borders
  static const Color borderLight = Color(0xFFE5E5E8);
  static const Color borderDark = Color(0xFF262626);

  // Text
  static const Color textLight = Color(0xFF000000);
  static const Color textDark = Color(0xFFFFFFFF);
  static const Color textSubLight = Color(0xFF6E6E73);
  static const Color textSubDark = Color(0xFFA1A1A6);

  // Financial Status Colors (PRESERVED AS INSTRUCTED)
  static const Color positiveGreen = Color(0xFF27AE60);
  static const Color negativeRed = Color(0xFFFF4D4F);
  static const Color neutralGray = Color(0xFFAAAAAA);

  // Avatar Colors
  static const List<Color> avatarColors = [
    Color(0xFF333333),
    Color(0xFF4A4A4A),
    Color(0xFF5C5C5C),
    Color(0xFF222222),
    Color(0xFF2E2E3A),
    Color(0xFF3E3E50),
    Color(0xFF474755),
    Color(0xFF303038),
  ];

  static Color forName(String? name) {
    if (name == null || name.isEmpty) return avatarColors[0];
    final code = name.codeUnitAt(0);
    return avatarColors[code % avatarColors.length];
  }
}
