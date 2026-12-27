import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class WatchTheme {
  static const Color pureBlack = Color(0xFF000000);
  static const Color pureWhite = Color(0xFFFFFFFF);
  static const Color dangerRed = Color(0xFFEF4444);

  static const Color _darkSurface = Color(0xFF111111);
  static const Color _darkSurfaceContainer = Color(0xFF1A1A1A);
  static const Color _darkSurfaceContainerHighest = Color(0xFF262626);
  static const Color _darkOutline = Color(0xFF2C2C2C);
  static const Color _darkMuted = Color(0xFF9E9E9E);

  static const Color _lightBackground = Color(0xFFFFFFFF);
  static const Color _lightSurface = Color(0xFFF4F4F4);
  static const Color _lightContainer = Color(0xFFEAEAEA);
  static const Color _lightOutline = Color(0xFFD6D6D6);
  static const Color _lightMuted = Color(0xFF666666);

  static List<Color> getGradientColors(String themeId, bool isDark) {
    if (!isDark) {
      return switch (themeId) {
        'mist' => const [Color(0xFFFFFFFF), Color(0xFFF0F0F0), Color(0xFFFFFFFF)],
        _ => const [Color(0xFFFFFFFF), Color(0xFFFFFFFF)],
      };
    }

    return switch (themeId) {
      'carbon' => const [Color(0xFF000000), Color(0xFF0F0F0F), Color(0xFF000000)],
      _ => const [Color(0xFF000000), Color(0xFF000000)],
    };
  }

  static ThemeData light() {
    const scheme = ColorScheme(
      brightness: Brightness.light,
      primary: pureBlack,
      onPrimary: pureWhite,
      primaryContainer: Color(0xFFE5E5E5),
      onPrimaryContainer: pureBlack,
      secondary: Color(0xFF3F3F46),
      onSecondary: pureWhite,
      secondaryContainer: Color(0xFFEEEEEE),
      onSecondaryContainer: pureBlack,
      surface: _lightSurface,
      onSurface: pureBlack,
      surfaceContainer: _lightContainer,
      surfaceContainerHighest: Color(0xFFDCDCDC),
      onSurfaceVariant: _lightMuted,
      outline: _lightOutline,
      outlineVariant: Color(0xFFE4E4E4),
      error: dangerRed,
      onError: pureWhite,
    );

    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      brightness: Brightness.light,
      visualDensity: VisualDensity.compact,
      scaffoldBackgroundColor: _lightBackground,
      canvasColor: _lightBackground,
      cardColor: _lightSurface,
      shadowColor: Colors.black,
    );

    return base.copyWith(
      textTheme: _safeTextTheme(base.textTheme),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: pureBlack,
        elevation: 0,
      ),
      cardTheme: CardThemeData(
        color: _lightSurface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: _lightOutline, width: 0.8),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? pureWhite : pureBlack,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? pureBlack
              : const Color(0xFFD4D4D4),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: _lightSurface,
        hintStyle: const TextStyle(color: _lightMuted, fontSize: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: _lightOutline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: pureBlack, width: 1.2),
        ),
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: pureBlack,
        contentTextStyle: TextStyle(color: pureWhite, fontSize: 12),
      ),
    );
  }

  static ThemeData dark() {
    const scheme = ColorScheme(
      brightness: Brightness.dark,
      primary: pureWhite,
      onPrimary: pureBlack,
      primaryContainer: _darkSurfaceContainerHighest,
      onPrimaryContainer: pureWhite,
      secondary: Color(0xFFD4D4D4),
      onSecondary: pureBlack,
      secondaryContainer: _darkSurfaceContainer,
      onSecondaryContainer: pureWhite,
      surface: _darkSurface,
      onSurface: pureWhite,
      surfaceContainer: _darkSurfaceContainer,
      surfaceContainerHighest: _darkSurfaceContainerHighest,
      onSurfaceVariant: _darkMuted,
      outline: _darkOutline,
      outlineVariant: Color(0xFF1F1F1F),
      error: dangerRed,
      onError: pureWhite,
    );

    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      brightness: Brightness.dark,
      visualDensity: VisualDensity.compact,
      scaffoldBackgroundColor: pureBlack,
      canvasColor: pureBlack,
      cardColor: _darkSurface,
      dialogTheme: const DialogThemeData(backgroundColor: _darkSurface),
      shadowColor: pureBlack,
    );

    return base.copyWith(
      textTheme: _safeTextTheme(base.textTheme),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: pureWhite,
        elevation: 0,
      ),
      cardTheme: CardThemeData(
        color: _darkSurface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: _darkOutline, width: 0.9),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? pureBlack : pureWhite,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? pureWhite
              : _darkSurfaceContainerHighest,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: _darkSurfaceContainer,
        hintStyle: const TextStyle(color: _darkMuted, fontSize: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: _darkOutline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: pureWhite, width: 1.2),
        ),
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: _darkSurfaceContainer,
        contentTextStyle: TextStyle(color: pureWhite, fontSize: 12),
      ),
    );
  }

  static TextTheme _safeTextTheme(TextTheme base) {
    try {
      return GoogleFonts.interTextTheme(base);
    } catch (_) {
      return base;
    }
  }
}
