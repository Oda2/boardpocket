import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// BoardPocket palette — "European game box" direction approved Dec 2026:
/// warm cream paper, natural ink colors (sage, terracotta, mustard,
/// petrol, wine) and serif display titles, like a modern board game cover.
class AppColors {
  // Brand / accents (natural inks)
  static const Color primary = Color(0xFFC05A2E); // terracotta
  static const Color primaryLight = Color(0xFFD97B52);
  static const Color primaryDark = Color(0xFF9C4526);
  static const Color sage = Color(0xFF7A9B76);
  static const Color sageDark = Color(0xFF4F7050);
  static const Color mustard = Color(0xFFD9A441);
  static const Color petrol = Color(0xFF2F5D62);
  static const Color wine = Color(0xFF7B3B4F);

  // Light — warm cream paper
  static const Color backgroundLight = Color(0xFFF7F0E1);
  static const Color surfaceLight = Color(0xFFFFF9EE);
  static const Color textLight = Color(0xFF2E3B2F);
  static const Color textSecondaryLight = Color(0xFF756C5B);
  static const Color borderLight = Color(0xFFE3D5BE);

  // Dark — deep green-brown, same inks
  static const Color backgroundDark = Color(0xFF1E2A22);
  static const Color surfaceDark = Color(0xFF2A382C);
  static const Color textDark = Color(0xFFF3EBD8);
  static const Color textSecondaryDark = Color(0xFFB8AE97);
  static const Color borderDark = Color(0xFF3E4F3E);
}

/// Closed corner-radius scale. Use these instead of ad-hoc values.
class AppRadius {
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 20;
  static const double pill = 9999;
}

class AppTheme {
  /// Closed type scale. Display/headline in Fraunces (serif, game-box
  /// feel); body/labels in Plus Jakarta Sans. Minimum size is 12.
  static TextTheme _textTheme(Color text, Color secondary) {
    TextStyle serif(double size, FontWeight weight) => GoogleFonts.fraunces(
      fontSize: size,
      fontWeight: weight,
      color: text,
      height: 1.15,
    );
    TextStyle sans(double size, FontWeight weight, [Color? color]) =>
        GoogleFonts.plusJakartaSans(
          fontSize: size,
          fontWeight: weight,
          color: color ?? text,
          height: 1.35,
        );
    return TextTheme(
      displayLarge: serif(40, FontWeight.w700),
      displayMedium: serif(32, FontWeight.w700),
      displaySmall: serif(28, FontWeight.w700),
      headlineLarge: serif(28, FontWeight.w700),
      headlineMedium: serif(24, FontWeight.w600),
      headlineSmall: serif(20, FontWeight.w600),
      titleLarge: serif(20, FontWeight.w600),
      titleMedium: sans(16, FontWeight.w700),
      titleSmall: sans(14, FontWeight.w700),
      bodyLarge: sans(16, FontWeight.w400),
      bodyMedium: sans(14, FontWeight.w400),
      bodySmall: sans(12, FontWeight.w400, secondary),
      labelLarge: sans(14, FontWeight.w700),
      labelMedium: sans(12, FontWeight.w600),
      labelSmall: sans(12, FontWeight.w600, secondary),
    );
  }

  static ThemeData get lightTheme => _build(Brightness.light);
  static ThemeData get darkTheme => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final background = isDark
        ? AppColors.backgroundDark
        : AppColors.backgroundLight;
    final surface = isDark ? AppColors.surfaceDark : AppColors.surfaceLight;
    final text = isDark ? AppColors.textDark : AppColors.textLight;
    final secondary = isDark
        ? AppColors.textSecondaryDark
        : AppColors.textSecondaryLight;
    final border = isDark ? AppColors.borderDark : AppColors.borderLight;

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      primaryColor: AppColors.primary,
      scaffoldBackgroundColor: background,
      fontFamily: GoogleFonts.plusJakartaSans().fontFamily,
      textTheme: _textTheme(text, secondary),
      colorScheme: ColorScheme(
        brightness: brightness,
        primary: AppColors.primary,
        onPrimary: Colors.white,
        secondary: AppColors.sageDark,
        onSecondary: Colors.white,
        tertiary: AppColors.mustard,
        onTertiary: AppColors.textLight,
        error: AppColors.wine,
        onError: Colors.white,
        surface: surface,
        onSurface: text,
        onSurfaceVariant: secondary,
        outline: border,
      ),
      appBarTheme: AppBarTheme(
        elevation: 0,
        centerTitle: true,
        backgroundColor: background.withValues(alpha: 0.85),
        foregroundColor: text,
        titleTextStyle: GoogleFonts.fraunces(
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: text,
        ),
      ),
      // Bug fix: card colors were swapped between light and dark themes.
      cardTheme: CardThemeData(
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: border),
        ),
        color: surface,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(9999),
          ),
          textStyle: GoogleFonts.plusJakartaSans(
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 3,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(9999),
        ),
        extendedTextStyle: GoogleFonts.plusJakartaSans(
          fontWeight: FontWeight.bold,
          fontSize: 15,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.primary,
          textStyle: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w600),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(9999),
          borderSide: BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(9999),
          borderSide: BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(9999),
          borderSide: const BorderSide(color: AppColors.sageDark, width: 2),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 20,
          vertical: 16,
        ),
        hintStyle: GoogleFonts.plusJakartaSans(color: secondary),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: surface,
        selectedColor: AppColors.sageDark,
        labelStyle: GoogleFonts.plusJakartaSans(
          fontWeight: FontWeight.w600,
          color: text,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(9999),
          side: BorderSide(color: border),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: BorderSide(color: border),
        ),
        titleTextStyle: GoogleFonts.fraunces(
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: text,
        ),
        contentTextStyle: GoogleFonts.plusJakartaSans(
          fontSize: 14,
          color: secondary,
          height: 1.35,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: isDark ? AppColors.surfaceDark : AppColors.textLight,
        contentTextStyle: GoogleFonts.plusJakartaSans(
          fontSize: 14,
          color: AppColors.textDark,
        ),
        actionTextColor: AppColors.mustard,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.primary,
          side: const BorderSide(color: AppColors.primary),
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.pill),
          ),
          textStyle: GoogleFonts.plusJakartaSans(
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: AppColors.primary,
          minimumSize: const Size(48, 48),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.selected) ? Colors.white : secondary,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? AppColors.sageDark
              : border,
        ),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: background.withValues(alpha: 0.95),
        selectedItemColor: AppColors.sageDark,
        unselectedItemColor: secondary,
        type: BottomNavigationBarType.fixed,
        elevation: 0,
      ),
    );
  }
}
