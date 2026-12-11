import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
    final bg = isDark ? AppTokens.darkBg : AppTokens.lightBg;

    final scheme = isDark
        ? const ColorScheme(
            brightness: Brightness.dark,
            primary: AppTokens.darkPrimary,
            onPrimary: AppTokens.darkOnPrimary,
            primaryContainer: AppTokens.darkIconTile,
            onPrimaryContainer: AppTokens.darkLink,
            secondary: AppTokens.darkLink,
            onSecondary: AppTokens.darkOnPrimary,
            // A pale tint with link-blue text: used by the selected tab,
            // selected chips, the segmented control, and tonal buttons.
            secondaryContainer: AppTokens.darkIconTile,
            onSecondaryContainer: AppTokens.darkLink,
            surface: AppTokens.darkSurface,
            onSurface: AppTokens.darkText,
            onSurfaceVariant: AppTokens.darkMuted,
            outline: AppTokens.darkOutline,
            outlineVariant: Color(0xFF2A2E3A),
            surfaceContainerHighest: AppTokens.darkIconTile,
            inverseSurface: AppTokens.darkText,
            onInverseSurface: AppTokens.darkBg,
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
            secondaryContainer: AppTokens.lightIconTile,
            onSecondaryContainer: AppTokens.lightLink,
            surface: AppTokens.lightSurface,
            onSurface: AppTokens.lightText,
            onSurfaceVariant: AppTokens.lightMuted,
            outline: AppTokens.lightOutline,
            outlineVariant: Color(0xFFE0E0E0),
            surfaceContainerHighest: AppTokens.lightIconTile,
            inverseSurface: AppTokens.lightText,
            onInverseSurface: AppTokens.lightSurface,
            error: AppTokens.overdueLight,
            onError: AppTokens.lightOnPrimary,
            errorContainer: AppTokens.overdueBgLight,
            onErrorContainer: AppTokens.overdueLight,
          );

    final textTheme = TextTheme(
      // Space Grotesk for the big headings, Inter for everything else.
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

      headlineMedium: GoogleFonts.inter(
        fontSize: 22, fontWeight: FontWeight.bold, color: scheme.onSurface),
      // Page titles ("Dashboard", "More", ...): bigger than sheet titles.
      headlineSmall: GoogleFonts.spaceGrotesk(
        fontSize: 24,
        fontWeight: FontWeight.bold,
        color: scheme.onSurface,
        height: 1.2,
      ),

      titleLarge: GoogleFonts.inter(
        fontSize: 20, fontWeight: FontWeight.bold, color: scheme.onSurface),
      titleMedium: GoogleFonts.inter(
        fontSize: 16, fontWeight: FontWeight.w600, color: scheme.onSurface),
      titleSmall: GoogleFonts.inter(
        fontSize: 14, fontWeight: FontWeight.w600, color: scheme.onSurface),

      bodyLarge: GoogleFonts.inter(
        fontSize: 16, fontWeight: FontWeight.w400,
        color: scheme.onSurface, height: 1.4),
      bodyMedium: GoogleFonts.inter(
        fontSize: 16, fontWeight: FontWeight.w400,
        color: scheme.onSurfaceVariant, height: 1.4),
      bodySmall: GoogleFonts.inter(
        fontSize: 13, fontWeight: FontWeight.w400,
        color: scheme.onSurfaceVariant, height: 1.4),

      labelLarge: GoogleFonts.inter(
        fontSize: 14, fontWeight: FontWeight.w600, color: scheme.onSurface),
      labelMedium: GoogleFonts.inter(
        fontSize: 13, fontWeight: FontWeight.w500, color: scheme.onSurfaceVariant),
      labelSmall: GoogleFonts.inter(
        fontSize: 12, fontWeight: FontWeight.w500, color: scheme.onSurfaceVariant),
    );

    OutlineInputBorder border(Color color, double width) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.field),
          borderSide: BorderSide(color: color, width: width),
        );

    // Snackbars are dark in light mode and light in dark mode, so the
    // action link needs the opposite color.
    final snackAction = isDark ? AppTokens.lightLink : AppTokens.darkLink;

    // The floating button label is 16 px, which is too small for white on
    // #4D6BFE (about 4.3:1). In light mode it uses the darker blue.
    final fabBg = isDark ? scheme.primary : scheme.secondary;
    final fabFg = isDark ? scheme.onPrimary : scheme.onSecondary;

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      scaffoldBackgroundColor: bg,
      colorScheme: scheme,
      textTheme: textTheme,
      fontFamily: GoogleFonts.inter().fontFamily,

      appBarTheme: AppBarTheme(
        backgroundColor: bg,
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge,
        // Status bar icons that stay readable in both modes.
        systemOverlayStyle: (isDark
                ? SystemUiOverlayStyle.light
                : SystemUiOverlayStyle.dark)
            .copyWith(statusBarColor: Colors.transparent),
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
        helperStyle: GoogleFonts.inter(
          fontSize: 13, color: scheme.onSurfaceVariant),
        errorStyle: GoogleFonts.inter(fontSize: 13, color: scheme.error),
        errorMaxLines: 2,
        // The prefix icon follows focus and error states.
        prefixIconColor: WidgetStateColor.resolveWith((states) {
          if (states.contains(WidgetState.error)) return scheme.error;
          if (states.contains(WidgetState.focused)) return scheme.primary;
          return scheme.onSurfaceVariant;
        }),
        suffixIconColor: scheme.onSurfaceVariant,
        border: border(scheme.outline, 1.5),
        enabledBorder: border(scheme.outline, 1.5),
        disabledBorder: border(scheme.outline.withValues(alpha: 0.4), 1),
        focusedBorder: border(scheme.primary, 2),
        errorBorder: border(scheme.error, 1.5),
        focusedErrorBorder: border(scheme.error, 2),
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
          // A disabled or busy button keeps its brand color but is dimmed,
          // so it reads as "waiting" and not as "working".
          disabledBackgroundColor: scheme.primary.withValues(alpha: 0.55),
          disabledForegroundColor: scheme.onPrimary.withValues(alpha: 0.85),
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
        surfaceTintColor: Colors.transparent,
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

      // ----- Bottom navigation: pale pill and link-blue selected tab -----
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        height: 72,
        indicatorColor: scheme.secondaryContainer,
        indicatorShape: const StadiumBorder(),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 24,
            color: selected
                ? scheme.onSecondaryContainer
                : scheme.onSurfaceVariant,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return GoogleFonts.inter(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? scheme.onSurface : scheme.onSurfaceVariant,
          );
        }),
      ),

      // ----- Floating action button -----
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: fabBg,
        foregroundColor: fabFg,
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card)),
        extendedTextStyle: GoogleFonts.inter(
          fontSize: 16, fontWeight: FontWeight.bold),
      ),

      // ----- Chips (filters) -----
      chipTheme: ChipThemeData(
        backgroundColor: scheme.surface,
        selectedColor: scheme.secondaryContainer,
        checkmarkColor: scheme.onSecondaryContainer,
        side: BorderSide(color: scheme.outline.withValues(alpha: 0.5)),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.pill)),
        labelStyle: GoogleFonts.inter(
          fontSize: 14, fontWeight: FontWeight.w600, color: scheme.onSurface),
      ),

      // ----- Segmented control (expense period) -----
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          foregroundColor: scheme.onSurface,
          selectedForegroundColor: scheme.onSecondaryContainer,
          selectedBackgroundColor: scheme.secondaryContainer,
          side: BorderSide(color: scheme.outline),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12)),
          textStyle: GoogleFonts.inter(
            fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),

      // ----- Snackbars: floating, so they never hide behind the FAB -----
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: scheme.inverseSurface,
        contentTextStyle: GoogleFonts.inter(
          fontSize: 14, color: scheme.onInverseSurface),
        actionTextColor: snackAction,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12)),
      ),

      // ----- Dialogs and bottom sheets -----
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20)),
        titleTextStyle: textTheme.titleLarge,
        contentTextStyle: textTheme.bodyMedium,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surface,
        modalBackgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        dragHandleColor: scheme.outline,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      ),

      popupMenuTheme: PopupMenuThemeData(
        color: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: scheme.outline.withValues(alpha: 0.2)),
        ),
        textStyle: GoogleFonts.inter(fontSize: 15, color: scheme.onSurface),
      ),

      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: scheme.primary,
        linearTrackColor: scheme.surfaceContainerHighest,
        circularTrackColor: Colors.transparent,
      ),

      listTileTheme: ListTileThemeData(
        iconColor: scheme.onSurfaceVariant,
      ),

      textSelectionTheme: TextSelectionThemeData(
        cursorColor: scheme.primary,
        selectionColor: scheme.primary.withValues(alpha: 0.3),
        selectionHandleColor: scheme.primary,
      ),
    );
  }
}