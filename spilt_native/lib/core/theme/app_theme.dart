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

/// Global controller to synchronize circular reveal wave transitions across
/// both the Profile tab screen and the MainShell floating navigation bar.
class ThemeTransitionController extends ChangeNotifier {
  static final ThemeTransitionController instance = ThemeTransitionController._();
  ThemeTransitionController._();

  bool isTransitioning = false;
  bool isDragging = false;
  double progress = 0.0;
  Offset toggleCenter = Offset.zero;
  Rect toggleRect = Rect.zero;
  double maxRadius = 1000.0;
  bool targetIsDark = false;
  bool waveTouchedTop = false;

  void update({
    required bool isTransitioning,
    bool isDragging = false,
    double progress = 0.0,
    Offset toggleCenter = Offset.zero,
    Rect toggleRect = Rect.zero,
    double maxRadius = 1000.0,
    bool targetIsDark = false,
  }) {
    this.isTransitioning = isTransitioning;
    this.isDragging = isDragging;
    this.progress = progress;
    this.toggleCenter = toggleCenter;
    this.toggleRect = toggleRect;
    this.maxRadius = maxRadius;
    this.targetIsDark = targetIsDark;

    // Real-time status bar icon brightness tracking with hysteresis:
    // When the expanding wave crosses the top of the screen (currentRadius >= threshold + 10),
    // waveTouchedTop becomes true, allowing MainShell's AnnotatedRegion to update in real time
    // on both single-tap animations and interactive drags without flickering.
    if (isTransitioning && toggleCenter.dy > 0 && maxRadius > 0) {
      final currentRadius = maxRadius * progress;
      final threshold = toggleCenter.dy;
      const hysteresis = 10.0;

      if (!waveTouchedTop && currentRadius >= (threshold + hysteresis)) {
        waveTouchedTop = true;
      } else if (waveTouchedTop && currentRadius <= (threshold - hysteresis)) {
        waveTouchedTop = false;
      }
    } else if (!isTransitioning) {
      waveTouchedTop = false;
    }

    notifyListeners();
  }

  void reset() {
    isTransitioning = false;
    isDragging = false;
    progress = 0.0;
    toggleCenter = Offset.zero;
    toggleRect = Rect.zero;
    targetIsDark = false;
    waveTouchedTop = false;
    notifyListeners();
  }
}
