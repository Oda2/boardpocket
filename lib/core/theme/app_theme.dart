import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

/// BoardPocket palette — "European game box" direction approved Dec 2026:
/// warm cream paper, natural ink colors (sage, terracotta, mustard,
/// petrol, wine) and serif display titles, like a modern board game cover.
class AppColors {
  // Brand / accents (natural inks). These fixed inks are for decorative
  // fills, gradients and fixed-background art (share card, scanner panel,
  // category badges with white labels). Text and icons on a themed
  // surface must use the adaptive ColorScheme tokens instead (P1-33):
  // sageDark/wine vanish on the dark green-brown and mustard vanishes on
  // the cream paper, so each ink has a per-brightness token below.
  static const Color primary = Color(0xFFC05A2E); // terracotta
  static const Color primaryLight = Color(0xFFD97B52);
  static const Color primaryDark = Color(0xFF9C4526);
  static const Color sage = Color(0xFF7A9B76);
  static const Color sageDark = Color(0xFF4F7050);
  static const Color mustard = Color(0xFFD9A441);
  static const Color petrol = Color(0xFF2F5D62);
  static const Color wine = Color(0xFF7B3B4F);

  // Adaptive ink variants backing the ColorScheme tokens. The light
  // scheme keeps sageDark/wine as-is (they already pass on cream) and
  // darkens mustard; the dark scheme lightens sage/wine and keeps
  // mustard. Every text/icon token clears WCAG 4.5:1 on both the
  // scaffold background and the surface of its brightness (pinned by
  // test/plan_p1c_theme_test.dart).
  static const Color sageLight = Color(0xFFA9C6A3); // dark secondary
  static const Color mustardDark = Color(0xFF8A5A10); // light tertiary
  static const Color wineLight = Color(0xFFE8A9BC); // dark error

  // Containers (tinted fills) with their readable foregrounds.
  static const Color primaryContainerLight = Color(0xFFF5DBC9);
  static const Color onPrimaryContainerLight = Color(0xFF7A3418);
  static const Color primaryContainerDark = Color(0xFF6E341E);
  static const Color onPrimaryContainerDark = Color(0xFFF5CDB2);
  static const Color secondaryContainerLight = Color(0xFFDCE8D8);
  static const Color onSecondaryContainerLight = Color(0xFF2F4A33);
  static const Color secondaryContainerDark = Color(0xFF3D5238);
  static const Color onSecondaryContainerDark = Color(0xFFDCE8D8);
  static const Color tertiaryContainerLight = Color(0xFFF1DFB8);
  static const Color onTertiaryContainerLight = Color(0xFF5F3E08);
  static const Color tertiaryContainerDark = Color(0xFF5A4315);
  static const Color onTertiaryContainerDark = Color(0xFFF1DFB8);
  static const Color errorContainerLight = Color(0xFFF3DDE3);
  static const Color onErrorContainerLight = Color(0xFF5C2739);
  static const Color errorContainerDark = Color(0xFF5C2739);
  static const Color onErrorContainerDark = Color(0xFFF3DDE3);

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

  /// P1-35: start from a seed-generated scheme so every Material token
  /// (containers, fixed variants, surface ramps, inverse colors) exists
  /// and stays harmonious, then override the identity-bearing tokens:
  /// cream paper + terracotta in light, green-brown in dark, and the
  /// sage/mustard/wine inks adapted per brightness (P1-33) so text and
  /// icons using secondary/tertiary/error keep >= 4.5:1 contrast.
  static ColorScheme _colorScheme(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final seeded = ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      brightness: brightness,
    );
    return seeded.copyWith(
      primary: AppColors.primary,
      onPrimary: Colors.white,
      primaryContainer: isDark
          ? AppColors.primaryContainerDark
          : AppColors.primaryContainerLight,
      onPrimaryContainer: isDark
          ? AppColors.onPrimaryContainerDark
          : AppColors.onPrimaryContainerLight,
      primaryFixed: AppColors.primaryContainerLight,
      primaryFixedDim: const Color(0xFFEBC3A6),
      onPrimaryFixed: AppColors.onPrimaryContainerLight,
      onPrimaryFixedVariant: AppColors.primaryDark,
      secondary: isDark ? AppColors.sageLight : AppColors.sageDark,
      onSecondary: isDark ? const Color(0xFF22301F) : Colors.white,
      secondaryContainer: isDark
          ? AppColors.secondaryContainerDark
          : AppColors.secondaryContainerLight,
      onSecondaryContainer: isDark
          ? AppColors.onSecondaryContainerDark
          : AppColors.onSecondaryContainerLight,
      secondaryFixed: AppColors.secondaryContainerLight,
      secondaryFixedDim: const Color(0xFFC4D8BE),
      onSecondaryFixed: AppColors.onSecondaryContainerLight,
      onSecondaryFixedVariant: const Color(0xFF42603F),
      tertiary: isDark ? AppColors.mustard : AppColors.mustardDark,
      onTertiary: isDark ? const Color(0xFF3A2A08) : Colors.white,
      tertiaryContainer: isDark
          ? AppColors.tertiaryContainerDark
          : AppColors.tertiaryContainerLight,
      onTertiaryContainer: isDark
          ? AppColors.onTertiaryContainerDark
          : AppColors.onTertiaryContainerLight,
      tertiaryFixed: AppColors.tertiaryContainerLight,
      tertiaryFixedDim: const Color(0xFFE4CD96),
      onTertiaryFixed: AppColors.onTertiaryContainerLight,
      onTertiaryFixedVariant: const Color(0xFF7A4E0C),
      error: isDark ? AppColors.wineLight : AppColors.wine,
      onError: isDark ? const Color(0xFF4A1E2E) : Colors.white,
      errorContainer: isDark
          ? AppColors.errorContainerDark
          : AppColors.errorContainerLight,
      onErrorContainer: isDark
          ? AppColors.onErrorContainerDark
          : AppColors.onErrorContainerLight,
      surface: isDark ? AppColors.surfaceDark : AppColors.surfaceLight,
      onSurface: isDark ? AppColors.textDark : AppColors.textLight,
      surfaceDim: isDark ? const Color(0xFF16201A) : const Color(0xFFEADBBE),
      surfaceBright: isDark ? AppColors.borderDark : AppColors.surfaceLight,
      surfaceContainerLowest: isDark
          ? const Color(0xFF16201A)
          : const Color(0xFFFFFCF4),
      surfaceContainerLow: isDark
          ? const Color(0xFF223026)
          : const Color(0xFFFBF3E2),
      surfaceContainer: isDark
          ? AppColors.surfaceDark
          : AppColors.backgroundLight,
      surfaceContainerHigh: isDark
          ? const Color(0xFF334434)
          : const Color(0xFFF1E4CB),
      surfaceContainerHighest: isDark
          ? AppColors.borderDark
          : const Color(0xFFEADBBE),
      onSurfaceVariant: isDark
          ? AppColors.textSecondaryDark
          : AppColors.textSecondaryLight,
      outline: isDark ? AppColors.borderDark : AppColors.borderLight,
      outlineVariant: isDark
          ? const Color(0xFF4A5C4A)
          : const Color(0xFFD8C6A6),
      shadow: AppColors.backgroundDark,
      scrim: const Color(0xFF141D16),
      inverseSurface: isDark ? AppColors.textDark : AppColors.textLight,
      onInverseSurface: isDark ? AppColors.textLight : AppColors.textDark,
      inversePrimary: isDark ? AppColors.primaryDark : const Color(0xFFF0B48F),
      surfaceTint: AppColors.primary,
    );
  }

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
    final scheme = _colorScheme(brightness);

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      primaryColor: AppColors.primary,
      scaffoldBackgroundColor: background,
      fontFamily: GoogleFonts.plusJakartaSans().fontFamily,
      textTheme: _textTheme(text, secondary),
      colorScheme: scheme,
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
          borderSide: BorderSide(color: scheme.secondary, width: 2),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 20,
          vertical: 16,
        ),
        hintStyle: GoogleFonts.plusJakartaSans(color: secondary),
      ),
      // P1-34: the selected chip is a sage container with its matching
      // on-container label (the old fixed dark label sat on sageDark at
      // ~2.1:1 in light). Label color resolves per state so unselected
      // chips keep the body text color; the avatar/checkmark use the
      // secondary ink, readable on both surface and container.
      chipTheme: ChipThemeData(
        padding: EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        backgroundColor: surface,
        selectedColor: scheme.secondaryContainer,
        checkmarkColor: scheme.onSecondaryContainer,
        deleteIconColor: secondary,
        disabledColor: scheme.surfaceContainerHighest,
        labelStyle: GoogleFonts.plusJakartaSans(
          fontWeight: FontWeight.w600,
          color: text,
        ),
        secondaryLabelStyle: GoogleFonts.plusJakartaSans(
          fontWeight: FontWeight.w600,
          color: scheme.onSecondaryContainer,
        ),
        iconTheme: IconThemeData(color: scheme.secondary, size: 18),
        side: WidgetStateBorderSide.resolveWith(
          (states) => BorderSide(
            color: states.contains(WidgetState.selected)
                ? scheme.secondary
                : border,
          ),
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(9999),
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
        backgroundColor: scheme.inverseSurface,
        contentTextStyle: GoogleFonts.plusJakartaSans(
          fontSize: 14,
          color: scheme.onInverseSurface,
        ),
        actionTextColor: scheme.inversePrimary,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          // Opaque surface: outline buttons sit on the illustrated
          // background (game detail: expansion/loan/exit) and were
          // hard to read with a transparent fill (print 1 Jan 2027).
          backgroundColor: surface,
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
          (states) => states.contains(WidgetState.selected)
              ? scheme.onSecondary
              : secondary,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.selected) ? scheme.secondary : border,
        ),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: background.withValues(alpha: 0.95),
        selectedItemColor: scheme.secondary,
        unselectedItemColor: secondary,
        type: BottomNavigationBarType.fixed,
        elevation: 0,
      ),
    );
  }
}
