import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'app_colors.dart';

class AppTheme {
  AppTheme._();

  static ThemeData lightTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    scaffoldBackgroundColor: AppColors.bgLight,
    colorScheme: const ColorScheme.light(
      primary: Color(0xFF000000),
      secondary: AppColors.brandRed,
      surface: AppColors.cardLight,
      onPrimary: Colors.white,
      onSurface: AppColors.textLight,
    ),
    cardColor: AppColors.cardLight,
    dividerColor: AppColors.borderLight,
    textSelectionTheme: const TextSelectionThemeData(
      cursorColor: AppColors.brandRed,
      selectionColor: Color(0x33FF2040),
      selectionHandleColor: AppColors.brandRed,
    ),
    appBarTheme: const AppBarTheme(
      elevation: 0,
      backgroundColor: Colors.transparent,
      systemOverlayStyle: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
      ),
    ),
  );

  static ThemeData darkTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    scaffoldBackgroundColor: AppColors.bgDark,
    colorScheme: const ColorScheme.dark(
      primary: Color(0xFFFFFFFF),
      secondary: AppColors.brandRed,
      surface: AppColors.cardDark,
      onPrimary: Colors.black,
      onSurface: AppColors.textDark,
    ),
    cardColor: AppColors.cardDark,
    dividerColor: AppColors.borderDark,
    textSelectionTheme: const TextSelectionThemeData(
      cursorColor: AppColors.brandRed,
      selectionColor: Color(0x33FF2040),
      selectionHandleColor: AppColors.brandRed,
    ),
    appBarTheme: const AppBarTheme(
      elevation: 0,
      backgroundColor: Colors.transparent,
      systemOverlayStyle: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
      ),
    ),
  );
}

class ThemeController extends ChangeNotifier {
  static final ThemeController instance = ThemeController._();
  ThemeController._();

  bool _isDark = false;
  bool get isDark => _isDark;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _isDark = prefs.getBool('darkMode') ?? false;
    notifyListeners();
  }

  void setDark(bool value) {
    if (_isDark != value) {
      _isDark = value;
      notifyListeners();
      SharedPreferences.getInstance().then((prefs) => prefs.setBool('darkMode', value));
    }
  }

  void toggle() {
    setDark(!_isDark);
  }
}
