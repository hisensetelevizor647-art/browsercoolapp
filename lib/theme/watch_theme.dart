import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class WatchTheme {
  static const Color cyanPrimary = Color(0xFF22D3EE);
  static const Color violetSecondary = Color(0xFF8B5CF6);
  static const Color coralAccent = Color(0xFFF43F5E);
  static const Color emeraldAccent = Color(0xFF10B981);

  static const Color _lightPrimary = Color(0xFF0891B2);
  static const Color _lightSecondary = Color(0xFF7C3AED);
  static const Color _lightBackground = Color(0xFFF4F7FB);
  static const Color _lightSurface = Color(0xFFFFFFFF);

  static const Color _darkBackground = Color(0xFF000000);
  static const Color _darkSurface = Color(0xFF0C1018);
  static const Color _darkSurfaceContainer = Color(0xFF141B29);
  static const Color _darkSurfaceContainerHighest = Color(0xFF1D2638);
  static const Color _darkOutline = Color(0xFF1F293D);

  static List<Color> getGradientColors(String themeId, bool isDark) {
    if (!isDark) {
      switch (themeId) {
        case 'ocean':
          return const [Color(0xFFE0F7FA), Color(0xFFF0F9FF), Color(0xFFE8EEFF)];
        case 'sunset':
          return const [Color(0xFFFFF1F2), Color(0xFFFAF5FF), Color(0xFFF4F7FB)];
        default:
          return const [Color(0xFFF4F7FB), Color(0xFFEEF6FF), Color(0xFFF6F4FF)];
      }
    }

    switch (themeId) {
      case 'aurora':
        return const [
          Color(0xFF030B14),
          Color(0xFF0A061A),
          Color(0xFF031116),
          Color(0xFF000000),
        ];
      case 'ocean':
        return const [
          Color(0xFF001018),
          Color(0xFF021B29),
          Color(0xFF040D1B),
          Color(0xFF000000),
        ];
      case 'sunset':
        return const [
          Color(0xFF14060C),
          Color(0xFF1B0918),
          Color(0xFF0B0514),
          Color(0xFF000000),
        ];
      case 'amoled':
      default:
        return const [
          Color(0xFF000000),
          Color(0xFF03060B),
          Color(0xFF000000),
        ];
    }
  }

  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(
      seedColor: _lightPrimary,
      brightness: Brightness.light,
      primary: _lightPrimary,
      secondary: _lightSecondary,
      surface: _lightSurface,
      surfaceTint: _lightPrimary,
      error: coralAccent,
    );

    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      brightness: Brightness.light,
      visualDensity: VisualDensity.compact,
      scaffoldBackgroundColor: _lightBackground,
      shadowColor: const Color(0xFF0F172A),
    );

    return base.copyWith(
      textTheme: _safeTextTheme(base.textTheme),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: scheme.onSurface,
        elevation: 0,
      ),
      cardTheme: CardThemeData(
        color: scheme.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: scheme.outline.withValues(alpha: 0.14)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFFEFF3F9),
        hintStyle: TextStyle(
          color: scheme.onSurface.withValues(alpha: 0.45),
          fontSize: 12,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: scheme.outline.withValues(alpha: 0.16)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: _lightPrimary, width: 1.3),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: scheme.surface,
        contentTextStyle: TextStyle(color: scheme.onSurface, fontSize: 12),
      ),
    );
  }

  static ThemeData dark() {
    const scheme = ColorScheme(
      brightness: Brightness.dark,
      primary: cyanPrimary,
      onPrimary: Color(0xFF021016),
      primaryContainer: Color(0xFF0E2C38),
      onPrimaryContainer: Color(0xFFA5F3FC),
      secondary: violetSecondary,
      onSecondary: Colors.white,
      secondaryContainer: Color(0xFF271B4B),
      onSecondaryContainer: Color(0xFFDDD6FE),
      surface: _darkSurface,
      onSurface: Color(0xFFF8FAFC),
      surfaceContainer: _darkSurfaceContainer,
      surfaceContainerHighest: _darkSurfaceContainerHighest,
      onSurfaceVariant: Color(0xFF94A3B8),
      outline: _darkOutline,
      outlineVariant: Color(0xFF131A26),
      error: coralAccent,
      onError: Colors.white,
    );

    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      brightness: Brightness.dark,
      visualDensity: VisualDensity.compact,
      scaffoldBackgroundColor: _darkBackground,
      canvasColor: _darkBackground,
      cardColor: _darkSurface,
      dialogTheme: const DialogThemeData(backgroundColor: _darkSurface),
      shadowColor: Colors.black,
    );

    return base.copyWith(
      textTheme: _safeTextTheme(base.textTheme),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: Color(0xFFF8FAFC),
        elevation: 0,
      ),
      cardTheme: CardThemeData(
        color: _darkSurface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: _darkOutline, width: 1),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: _darkSurfaceContainer,
        hintStyle: const TextStyle(
          color: Color(0xFF64748B),
          fontSize: 12,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: _darkOutline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: cyanPrimary, width: 1.3),
        ),
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: _darkSurfaceContainer,
        contentTextStyle: TextStyle(color: Color(0xFFF8FAFC), fontSize: 12),
      ),
    );
  }

  static TextTheme _safeTextTheme(TextTheme base) {
    try {
      return GoogleFonts.spaceGroteskTextTheme(base);
    } catch (_) {
      return base;
    }
  }
}
