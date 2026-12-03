import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppSpacing {
  AppSpacing._();
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
  static const double screen = 24; // screen padding per spec
}

class AppRadius {
  AppRadius._();
  static const double field  = 14;
  static const double button = 14;
  static const double card   = 16;
  static const double pill   = 20;
}

class AppTokens {
  AppTokens._();

  // Light
  static const Color lightBg         = Color(0xFFF6F5F2);
  static const Color lightSurface    = Color(0xFFFFFFFF);
  static const Color lightOutline    = Color(0xFF8A8F98);
  static const Color lightText       = Color(0xFF16181D);
  static const Color lightMuted      = Color(0xFF4A4F57);
  static const Color lightPrimary    = Color(0xFF4D6BFE);
  static const Color lightOnPrimary  = Color(0xFFFFFFFF);
  static const Color lightLink       = Color(0xFF3550E5);
  static const Color lightIconTile   = Color(0xFFE8ECFF);

  // Dark
  static const Color darkBg          = Color(0xFF101218);
  static const Color darkSurface     = Color(0xFF1A1D26);
  static const Color darkOutline     = Color(0xFF6B7185);
  static const Color darkText        = Color(0xFFF2F4F8);
  static const Color darkMuted       = Color(0xFFB4BAC7);
  static const Color darkPrimary     = Color(0xFF7C93FF);
  static const Color darkOnPrimary   = Color(0xFF0B1020);
  static const Color darkLink        = Color(0xFF9DB0FF);
  static const Color darkIconTile    = Color(0xFF1F2747);

  // Fixed dark navy used on the mileage card in BOTH modes
  static const Color mileageCard     = Color(0xFF0F1533);

  // Status pills (word + color, never color alone)
  static const Color okLight         = Color(0xFF2E7D32);
  static const Color okBgLight       = Color(0xFFEDF7ED);
  static const Color okDark          = Color(0xFF81C784);
  static const Color okBgDark        = Color(0xFF1B3324);

  static const Color dueSoonLight    = Color(0xFFED6C02);
  static const Color dueSoonBgLight  = Color(0xFFFFF4E5);
  static const Color dueSoonDark     = Color(0xFFFFB74D);
  static const Color dueSoonBgDark   = Color(0xFF33210A);

  static const Color overdueLight    = Color(0xFFD32F2F);
  static const Color overdueBgLight  = Color(0xFFFDECEA);
  static const Color overdueDark     = Color(0xFFFF8A80);
  static const Color overdueBgDark   = Color(0xFF3B1A1D);
}

class AppTheme {
  AppTheme._();

  static ThemeData get light => _build(brightness: Brightness.light);
  static ThemeData get dark  => _build(brightness: Brightness.dark);

  static ThemeData _build({required Brightness brightness}) {
    final isDark = brightness == Brightness.dark;

    final scheme = isDark
        ? const ColorScheme(
            brightness: Brightness.dark,
            primary: AppTokens.darkPrimary,
            onPrimary: AppTokens.darkOnPrimary,
            primaryContainer: AppTokens.darkIconTile,
            onPrimaryContainer: AppTokens.darkLink,
            secondary: AppTokens.darkLink,
            onSecondary: AppTokens.darkOnPrimary,
            surface: AppTokens.darkSurface,
            onSurface: AppTokens.darkText,
            onSurfaceVariant: AppTokens.darkMuted,
            outline: AppTokens.darkOutline,
            outlineVariant: Color(0xFF2A2E3A),
            surfaceContainerHighest: AppTokens.darkIconTile,
            error: AppTokens.overdueDark,
            onError: AppTokens.darkOnPrimary,
            errorContainer: AppTokens.overdueBgDark,
            onErrorContainer: AppTokens.overdueDark,
          )
        : const ColorScheme(
            brightness: Brightness.light,
            primary: AppTokens.lightPrimary,
            onPrimary: AppTokens.lightOnPrimary,
            primaryContainer: AppTokens.lightIconTile,
            onPrimaryContainer: AppTokens.darkIconTile,
            secondary: AppTokens.lightLink,
            onSecondary: AppTokens.lightOnPrimary,
            surface: AppTokens.lightSurface,
            onSurface: AppTokens.lightText,
            onSurfaceVariant: AppTokens.lightMuted,
            outline: AppTokens.lightOutline,
            outlineVariant: Color(0xFFE0E0E0),
            surfaceContainerHighest: AppTokens.lightIconTile,
            error: AppTokens.overdueLight,
            onError: AppTokens.lightOnPrimary,
            errorContainer: AppTokens.overdueBgLight,
            onErrorContainer: AppTokens.overdueLight,
          );

    final textTheme = TextTheme(
      // Only the 32 pt headline is Space Grotesk Bold per spec.
      displayLarge: GoogleFonts.spaceGrotesk(
        fontSize: 32,
        fontWeight: FontWeight.bold,
        color: scheme.onSurface,
        height: 1.15,
      ),
      displayMedium: GoogleFonts.spaceGrotesk(
        fontSize: 28, fontWeight: FontWeight.bold, color: scheme.onSurface),
      displaySmall: GoogleFonts.spaceGrotesk(
        fontSize: 24, fontWeight: FontWeight.bold, color: scheme.onSurface),

      // Everything else: Inter.
      headlineMedium: GoogleFonts.inter(
        fontSize: 22, fontWeight: FontWeight.bold, color: scheme.onSurface),
      headlineSmall: GoogleFonts.inter(
        fontSize: 20, fontWeight: FontWeight.bold, color: scheme.onSurface),

      titleLarge: GoogleFonts.inter(
        fontSize: 20, fontWeight: FontWeight.bold, color: scheme.onSurface),
      titleMedium: GoogleFonts.inter(
        fontSize: 16, fontWeight: FontWeight.w600, color: scheme.onSurface),
      titleSmall: GoogleFonts.inter(
        fontSize: 14, fontWeight: FontWeight.w600, color: scheme.onSurface),

      bodyLarge: GoogleFonts.inter(
        fontSize: 16, fontWeight: FontWeight.w400, color: scheme.onSurface),
      bodyMedium: GoogleFonts.inter(
        fontSize: 16, fontWeight: FontWeight.w400, color: scheme.onSurfaceVariant),
      bodySmall: GoogleFonts.inter(
        fontSize: 13, fontWeight: FontWeight.w400, color: scheme.onSurfaceVariant),

      labelLarge: GoogleFonts.inter(
        fontSize: 14, fontWeight: FontWeight.w600, color: scheme.onSurface),
      labelMedium: GoogleFonts.inter(
        fontSize: 13, fontWeight: FontWeight.w500, color: scheme.onSurfaceVariant),
      labelSmall: GoogleFonts.inter(
        fontSize: 12, fontWeight: FontWeight.w500, color: scheme.onSurfaceVariant),
    );

    final inputBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.field),
      borderSide: BorderSide(color: scheme.outline, width: 1),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      scaffoldBackgroundColor: isDark ? AppTokens.darkBg : AppTokens.lightBg,
      colorScheme: scheme,
      textTheme: textTheme,
      fontFamily: GoogleFonts.inter().fontFamily,

      appBarTheme: AppBarTheme(
        backgroundColor: isDark ? AppTokens.darkBg : AppTokens.lightBg,
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge,
      ),

      // ----- Inputs: visible label + hint, 14 px corners, 2 px focus -----
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        // Per spec: label stays visible after the rider types.
        floatingLabelBehavior: FloatingLabelBehavior.always,
        labelStyle: GoogleFonts.inter(
          fontSize: 14, fontWeight: FontWeight.w600, color: scheme.onSurface),
        floatingLabelStyle: GoogleFonts.inter(
          fontSize: 14, fontWeight: FontWeight.w600, color: scheme.onSurface),
        hintStyle: GoogleFonts.inter(
          fontSize: 16, color: scheme.onSurfaceVariant),
        prefixIconColor: scheme.onSurfaceVariant,
        suffixIconColor: scheme.onSurfaceVariant,
        border: inputBorder,
        enabledBorder: inputBorder,
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.field),
          borderSide: BorderSide(color: scheme.primary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.field),
          borderSide: BorderSide(color: scheme.error, width: 1),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.field),
          borderSide: BorderSide(color: scheme.error, width: 2),
        ),
      ),

      // ----- Primary buttons: 52 px tall, 14 px corners, 19 bold label -----
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(double.infinity, 52),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.button)),
          textStyle: GoogleFonts.inter(
            fontSize: 19, fontWeight: FontWeight.bold),
          // Keep the button visually "on" during loading; we gate taps
          // in the widget instead of via `onPressed: null`.
          disabledBackgroundColor: scheme.primary,
          disabledForegroundColor: scheme.onPrimary,
        ),
      ),

      // ----- Outlined buttons: same shape/height, muted side -----
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(double.infinity, 52),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.button)),
          foregroundColor: scheme.onSurface,
          side: BorderSide(color: scheme.outline),
          textStyle: GoogleFonts.inter(
            fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),

      // ----- Text buttons: readable blue link, 48 px min tap target -----
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: scheme.secondary,
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 8),
          textStyle: GoogleFonts.inter(
            fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),

      // ----- Cards: 16 px corners, surface color, subtle outline -----
      cardTheme: CardThemeData(
        elevation: 0,
        color: scheme.surface,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
          side: BorderSide(color: scheme.outline.withValues(alpha: 0.15)),
        ),
      ),

      dividerTheme: DividerThemeData(
        color: scheme.outline.withValues(alpha: 0.2),
        thickness: 1,
        space: 1,
      ),

      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return scheme.primary;
          return scheme.outline;
        }),
      ),
    );
  }
}