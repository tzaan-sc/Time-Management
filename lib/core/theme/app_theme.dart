import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import 'cozy_palette.dart';

abstract final class AppTheme {
  static ThemeData light([CozyPaletteId paletteId = CozyPaletteId.matcha]) {
    return _build(CozyPalette.of(paletteId, isDark: false), isDark: false);
  }

  static ThemeData dark([CozyPaletteId paletteId = CozyPaletteId.matcha]) {
    return _build(CozyPalette.of(paletteId, isDark: true), isDark: true);
  }

  static ThemeData _build(CozyPalette p, {required bool isDark}) {
    final fontFamily = GoogleFonts.nunito().fontFamily;
    final scheme = ColorScheme(
      brightness: isDark ? Brightness.dark : Brightness.light,
      primary: p.nav,
      onPrimary: p.navOn,
      primaryContainer: isDark
          ? p.pastelSage
          : p.accentSoft.withValues(alpha: 0.45),
      onPrimaryContainer: p.ink,
      secondary: p.accent,
      onSecondary: const Color(0xFF2B220B),
      secondaryContainer: p.pastelHoney,
      onSecondaryContainer: p.ink,
      tertiary: p.pastelSky,
      onTertiary: p.ink,
      error: p.danger,
      onError: Colors.white,
      errorContainer: p.pastelPeach,
      onErrorContainer: p.ink,
      surface: p.paper,
      onSurface: p.ink,
      onSurfaceVariant: p.inkMuted,
      surfaceContainerLowest: p.card,
      surfaceContainerLow: p.card,
      surfaceContainer: isDark
          ? const Color(0xFF31352A)
          : const Color(0xFFF6F0E2),
      surfaceContainerHigh: isDark
          ? const Color(0xFF383C30)
          : const Color(0xFFEFE7D4),
      surfaceContainerHighest: isDark
          ? const Color(0xFF424738)
          : const Color(0xFFE7DEC7),
      outline: p.inkMuted.withValues(alpha: 0.45),
      outlineVariant: p.border,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: fontFamily,
      scaffoldBackgroundColor: p.paper,
      extensions: [CozyThemeExt(palette: p, isDark: isDark)],
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: p.nav,
        selectionColor: p.accentSoft.withValues(alpha: 0.55),
        selectionHandleColor: p.accent,
      ),
      scrollbarTheme: ScrollbarThemeData(
        thumbColor: WidgetStatePropertyAll(p.border),
        radius: const Radius.circular(CozyRadii.pill),
        thickness: const WidgetStatePropertyAll(5),
      ),
      cardTheme: CardThemeData(
        color: p.card,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(CozyRadii.card),
          side: BorderSide(color: p.border, width: 1.5),
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: p.paper,
        surfaceTintColor: Colors.transparent,
        foregroundColor: p.ink,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 24,
          fontWeight: FontWeight.w900,
          color: p.ink,
          letterSpacing: -0.4,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.card,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(CozyRadii.button),
          borderSide: BorderSide(color: p.border, width: 1.5),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(CozyRadii.button),
          borderSide: BorderSide(color: p.border, width: 1.5),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(CozyRadii.button),
          borderSide: BorderSide(color: p.nav, width: 2),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: p.nav,
          foregroundColor: p.navOn,
          textStyle: TextStyle(
            fontFamily: fontFamily,
            fontWeight: FontWeight.w800,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(CozyRadii.button),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: p.ink,
          side: BorderSide(color: p.border, width: 1.6),
          textStyle: TextStyle(
            fontFamily: fontFamily,
            fontWeight: FontWeight.w700,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(CozyRadii.button),
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: p.card,
        selectedColor: p.accentSoft.withValues(alpha: isDark ? 0.42 : 0.65),
        side: BorderSide(color: p.border, width: 1.4),
        labelStyle: TextStyle(
          fontFamily: fontFamily,
          fontWeight: FontWeight.w700,
          color: p.ink,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(CozyRadii.pill),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: p.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(CozyRadii.bento),
          side: BorderSide(color: p.border, width: 1.5),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: p.card,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(CozyRadii.bento),
          ),
        ),
      ),
      dividerTheme: DividerThemeData(color: p.border, space: 1, thickness: 1.2),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: p.nav,
        indicatorColor: p.accentSoft,
        selectedIconTheme: IconThemeData(color: p.ink),
        unselectedIconTheme: IconThemeData(
          color: p.navOn.withValues(alpha: 0.78),
        ),
        selectedLabelTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontWeight: FontWeight.w800,
          color: p.navOn,
        ),
        unselectedLabelTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontWeight: FontWeight.w600,
          color: p.navOn.withValues(alpha: 0.78),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: p.nav,
        indicatorColor: p.accentSoft,
        height: 68,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontFamily: fontFamily,
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
            color: selected ? p.navOn : p.navOn.withValues(alpha: 0.78),
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? p.ink : p.navOn.withValues(alpha: 0.85),
          );
        }),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: p.ink,
        contentTextStyle: TextStyle(
          fontFamily: fontFamily,
          color: p.paper,
          fontWeight: FontWeight.w700,
        ),
        actionTextColor: p.accentSoft,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(CozyRadii.button),
        ),
      ),
    );
  }
}
