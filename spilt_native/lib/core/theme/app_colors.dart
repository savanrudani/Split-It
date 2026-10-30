import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // Primary Gradient
  static const Color gradientStart = Color(0xFF667EEA);
  static const Color gradientMiddle = Color(0xFF764BA2);
  static const Color gradientEnd = Color(0xFFD83180);
  static const Color accentPurple = Color(0xFF764BA2);

  static const LinearGradient primaryGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [gradientStart, gradientMiddle, gradientEnd],
    stops: [0.0, 0.7, 1.0],
  );

  static const LinearGradient twoColorGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF667EEA), Color(0xFF764BA2)],
  );

  static const LinearGradient dangerGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFF5576C), Color(0xFFF093FB)],
  );

  // Backgrounds
  static const Color bgLight = Color(0xFFF7F8FC);
  static const Color bgDark = Color(0xFF0F0F1A);

  // Cards
  static const Color cardLight = Colors.white;
  static const Color cardDark = Color(0xFF1A1A2E);

  // Muted
  static const Color mutedLight = Color(0xFFF0F0F0);
  static const Color mutedDark = Color(0xFF252540);

  // Borders
  static const Color borderLight = Color(0xFFEEEEEE);
  static const Color borderDark = Color(0xFF2A2A45);

  // Text
  static const Color textLight = Color(0xFF1A1A2E);
  static const Color textDark = Color(0xFFF0F0FF);
  static const Color textSubLight = Color(0xFF888888);
  static const Color textSubDark = Color(0xFF9999BB);

  // Financial Status Colors
  static const Color positiveGreen = Color(0xFF27AE60);
  static const Color negativeRed = Color(0xFFE74C3C);
  static const Color neutralGray = Color(0xFFAAAAAA);

  // Avatar Colors
  static const List<Color> avatarColors = [
    Color(0xFF667EEA),
    Color(0xFFF093FB),
    Color(0xFFF5576C),
    Color(0xFF4FACFE),
    Color(0xFF43E97B),
    Color(0xFFFA709A),
    Color(0xFFA18CD1),
    Color(0xFFFDA085),
  ];

  static Color forName(String? name) {
    if (name == null || name.isEmpty) return avatarColors[0];
    final code = name.codeUnitAt(0);
    return avatarColors[code % avatarColors.length];
  }
}
