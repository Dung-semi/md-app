import 'package:material_ui/material_ui.dart';

/// Brand colours from SPEC section 18.
class AppColors {
  const AppColors._();

  static const primary = Color(0xFF2F6BFF);
  static const accent = Color(0xFFFF8A3D);
  static const lightBackground = Color(0xFFF7F8FA);
  static const textPrimary = Color(0xFF141414);
  static const textSecondary = Color(0xFF4B5563);

  // Dark mode, derived from the brand colours (contrast >= 4.5:1 for text).
  static const darkBackground = Color(0xFF0F1115);
  static const darkSurface = Color(0xFF1A1D23);
  static const darkPrimary = Color(0xFF7FA3FF);
  static const darkTextPrimary = Color(0xFFF2F3F5);
  static const darkTextSecondary = Color(0xFFB4BAC4);
}

class AppTheme {
  const AppTheme._();

  static ThemeData light() {
    final scheme =
        ColorScheme.fromSeed(
          seedColor: AppColors.primary,
          brightness: Brightness.light,
        ).copyWith(
          primary: AppColors.primary,
          onPrimary: Colors.white,
          secondary: AppColors.accent,
          onSecondary: Colors.white,
          surface: Colors.white,
          onSurface: AppColors.textPrimary,
          onSurfaceVariant: AppColors.textSecondary,
        );
    return _base(scheme, AppColors.lightBackground);
  }

  static ThemeData dark() {
    final scheme =
        ColorScheme.fromSeed(
          seedColor: AppColors.primary,
          brightness: Brightness.dark,
        ).copyWith(
          primary: AppColors.darkPrimary,
          onPrimary: AppColors.darkBackground,
          secondary: AppColors.accent,
          onSecondary: AppColors.darkBackground,
          surface: AppColors.darkSurface,
          onSurface: AppColors.darkTextPrimary,
          onSurfaceVariant: AppColors.darkTextSecondary,
        );
    return _base(scheme, AppColors.darkBackground);
  }

  static ThemeData _base(ColorScheme scheme, Color background) {
    return ThemeData(
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        filled: true,
        fillColor: scheme.surface,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          // Finite width: full-width buttons get it from a stretched Column; an
          // infinite one breaks dialog action rows and Rows.
          minimumSize: const Size(64, 52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        indicatorColor: scheme.primary.withValues(alpha: 0.18),
      ),
    );
  }
}
