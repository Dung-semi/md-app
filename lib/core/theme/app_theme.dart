import 'package:material_ui/material_ui.dart';

/// Brand colours from SPEC section 18 (logo, icon, splash, notifications).
class AppColors {
  const AppColors._();

  static const primary = Color(0xFF2F6BFF);
  static const accent = Color(0xFFFF8A3D);
}

/// "Biển đêm" palette (SPEC 18): deep sea blue, glowing gold, aqua light.
class Ocean {
  const Ocean._();

  static const deep = Color(0xFF041640); // bottom of the background
  static const mid = Color(0xFF07296E);
  static const top = Color(0xFF0B3FA8); // top of the background
  static const sheet = Color(0xFF0C2C72); // dialogs, bottom sheets, menus
  static const bar = Color(0xFF051B4D); // navigation bar

  static const gold = Color(0xFFFFB547); // main accent
  static const onGold = Color(0xFF2B1800);
  static const orange = Color(0xFFFF9A3D); // shutter, pins, badges
  static const onOrange = Color(0xFF2B1300);
  static const aqua = Color(0xFF7FD6FF); // light spots

  static const text = Color(0xFFF4F8FF);
  static const textMuted = Color(0xFFB8CBF2);

  /// Frosted glass fill for cards and inputs.
  static const glass = Color(0x1AFFFFFF); // white 10%
  static const glassStrong = Color(0x29FFFFFF); // white 16%
  static const glassBorder = Color(0x26FFFFFF); // white 15%

  /// Soft glow under glowing buttons.
  static List<BoxShadow> glow(Color c, {double blur = 24}) => [
    BoxShadow(
      color: c.withValues(alpha: 0.55),
      blurRadius: blur,
      spreadRadius: 1,
    ),
  ];
}

class AppTheme {
  const AppTheme._();

  /// The only theme: the app always looks like the ocean (SPEC 6, 18).
  static ThemeData ocean() {
    final scheme =
        ColorScheme.fromSeed(
          seedColor: AppColors.primary,
          brightness: Brightness.dark,
        ).copyWith(
          primary: Ocean.gold,
          onPrimary: Ocean.onGold,
          primaryContainer: const Color(0xFF1C4FC4),
          onPrimaryContainer: Ocean.text,
          secondary: Ocean.orange,
          onSecondary: Ocean.onOrange,
          secondaryContainer: const Color(0xFF16418F),
          onSecondaryContainer: Ocean.text,
          tertiary: Ocean.aqua,
          onTertiary: Ocean.deep,
          surface: Ocean.sheet,
          onSurface: Ocean.text,
          onSurfaceVariant: Ocean.textMuted,
          surfaceContainerLowest: Ocean.deep,
          surfaceContainerLow: const Color(0xFF0A2560),
          surfaceContainer: Ocean.sheet,
          surfaceContainerHigh: const Color(0xFF113580),
          surfaceContainerHighest: const Color(0x2EFFFFFF),
          outline: const Color(0x66FFFFFF),
          outlineVariant: Ocean.glassBorder,
          error: const Color(0xFFFF8A80),
          onError: const Color(0xFF3A0000),
          errorContainer: const Color(0xFF8C1D2A),
          onErrorContainer: const Color(0xFFFFDAD6),
        );

    final roundBorder = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
    );

    return ThemeData(
      colorScheme: scheme,
      // Transparent so the ocean background (MaterialApp.builder) shows.
      scaffoldBackgroundColor: Colors.transparent,
      canvasColor: Ocean.sheet,
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: Ocean.text,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: Ocean.text,
          fontSize: 22,
          fontWeight: FontWeight.w700,
        ),
      ),
      cardTheme: CardThemeData(
        color: Ocean.glass,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: Ocean.glassBorder),
        ),
      ),
      listTileTheme: const ListTileThemeData(
        iconColor: Ocean.aqua,
        textColor: Ocean.text,
      ),
      dividerTheme: const DividerThemeData(color: Ocean.glassBorder),
      dialogTheme: DialogThemeData(
        backgroundColor: Ocean.sheet,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: Ocean.glassBorder),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Ocean.sheet,
        surfaceTintColor: Colors.transparent,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: Ocean.sheet,
        shape: roundBorder,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: const Color(0xFF123A8C),
        contentTextStyle: const TextStyle(color: Ocean.text),
        actionTextColor: Ocean.gold,
        behavior: SnackBarBehavior.floating,
        shape: roundBorder,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Ocean.glass,
        hintStyle: const TextStyle(color: Ocean.textMuted),
        labelStyle: const TextStyle(color: Ocean.textMuted),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Ocean.glassBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Ocean.glassBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Ocean.gold, width: 1.5),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: Ocean.gold,
          foregroundColor: Ocean.onGold,
          disabledBackgroundColor: Ocean.glassStrong,
          // Finite width: full-width buttons get it from a stretched Column; an
          // infinite one breaks dialog action rows and Rows.
          minimumSize: const Size(64, 52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: Ocean.text,
          backgroundColor: Ocean.glass,
          side: const BorderSide(color: Ocean.glassBorder),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: Ocean.gold),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: Ocean.sheet,
        foregroundColor: Ocean.aqua,
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          backgroundColor: Ocean.sheet,
          foregroundColor: Ocean.text,
          selectedBackgroundColor: Ocean.gold,
          selectedForegroundColor: Ocean.onGold,
          side: const BorderSide(color: Ocean.glassBorder),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Ocean.bar.withValues(alpha: 0.92),
        surfaceTintColor: Colors.transparent,
        indicatorColor: Ocean.gold.withValues(alpha: 0.22),
        iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(
            color: s.contains(WidgetState.selected)
                ? Ocean.gold
                : Ocean.textMuted,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => TextStyle(
            fontSize: 12,
            fontWeight: s.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
            color: s.contains(WidgetState.selected)
                ? Ocean.gold
                : Ocean.textMuted,
          ),
        ),
      ),
      badgeTheme: const BadgeThemeData(
        backgroundColor: Ocean.orange,
        textColor: Ocean.onOrange,
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: Ocean.gold,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? Ocean.onGold : null,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? Ocean.gold : null,
        ),
      ),
    );
  }
}
