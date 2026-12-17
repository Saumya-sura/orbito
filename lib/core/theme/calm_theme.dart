import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'color_palette.dart';

class CalmTheme {
  static final Map<String, ThemeData> _themeCache = {};

  static ThemeData get lightTheme => lightThemeFor(OrbitoThemePalettes.activeTheme);
  static ThemeData get darkTheme => darkThemeFor(OrbitoThemePalettes.activeTheme);

  static ThemeData lightThemeFor(OrbitoVisualTheme visualTheme) {
    final key = 'l_${visualTheme.name}_${GoogleFonts.config.allowRuntimeFetching}';
    return _themeCache.putIfAbsent(key, () => _buildLightTheme(visualTheme));
  }

  static ThemeData _buildLightTheme(OrbitoVisualTheme visualTheme) {
    final preset = OrbitoThemePalettes.forTheme(visualTheme);
    final p = preset.light;
    final baseTheme = ThemeData.light(useMaterial3: true).textTheme;
    final fontTheme = GoogleFonts.config.allowRuntimeFetching
        ? GoogleFonts.plusJakartaSansTextTheme(baseTheme)
        : baseTheme;
    final textTheme = fontTheme.apply(
      bodyColor: p.textMain,
      displayColor: p.textMain,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: p.bg,
      extensions: [
        OrbitoThemeSpec(visualTheme: visualTheme, palette: p, isDark: false),
      ],
      colorScheme: ColorScheme.light(
        primary: p.primary,
        onPrimary: p.onPrimary,
        primaryContainer: p.primaryTint,
        onPrimaryContainer: p.primary,
        secondary: p.secondary,
        surface: p.surface,
        onSurface: p.textMain,
        outline: p.border,
        outlineVariant: p.surfaceInset,
        error: CalmColors.error,
      ),
      cardTheme: CardThemeData(
        color: p.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(p.cardRadius),
          side: BorderSide(color: p.border, width: 1),
        ),
        margin: EdgeInsets.zero,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: p.textMain),
        titleTextStyle: TextStyle(
          color: p.textMain,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.4,
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: p.border, width: 1),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: p.surface,
        elevation: 0,
        indicatorColor: p.primaryTint,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return IconThemeData(color: p.primary);
          }
          return IconThemeData(color: p.textMuted);
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return TextStyle(
              color: p.primary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            );
          }
          return TextStyle(
            color: p.textMuted,
            fontSize: 12,
            fontWeight: FontWeight.w500,
          );
        }),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.surfaceInset,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: p.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: p.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: p.primary, width: 1.5),
        ),
      ),
      textTheme: textTheme,
      sliderTheme: SliderThemeData(
        activeTrackColor: p.primary,
        inactiveTrackColor: p.border,
        thumbColor: p.primary,
        overlayColor: p.primary.withValues(alpha: 0.14),
        trackHeight: 4,
        tickMarkShape: SliderTickMarkShape.noTickMark,
      ),
      dividerTheme: DividerThemeData(
        color: p.border,
        thickness: 1,
        space: 1,
      ),
    );
  }

  static ThemeData darkThemeFor(OrbitoVisualTheme visualTheme) {
    final key = 'd_${visualTheme.name}_${GoogleFonts.config.allowRuntimeFetching}';
    return _themeCache.putIfAbsent(key, () => _buildDarkTheme(visualTheme));
  }

  static ThemeData _buildDarkTheme(OrbitoVisualTheme visualTheme) {
    final preset = OrbitoThemePalettes.forTheme(visualTheme);
    final p = preset.dark;
    final baseTheme = ThemeData.dark(useMaterial3: true).textTheme;
    final fontTheme = GoogleFonts.config.allowRuntimeFetching
        ? GoogleFonts.plusJakartaSansTextTheme(baseTheme)
        : baseTheme;
    final textTheme = fontTheme.apply(
      bodyColor: p.textMain,
      displayColor: p.textMain,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: p.bg,
      extensions: [
        OrbitoThemeSpec(visualTheme: visualTheme, palette: p, isDark: true),
      ],
      colorScheme: ColorScheme.dark(
        primary: p.primary,
        onPrimary: p.onPrimary,
        primaryContainer: p.primaryTint,
        onPrimaryContainer: p.primary,
        secondary: p.secondary,
        surface: p.surface,
        onSurface: p.textMain,
        outline: p.border,
        outlineVariant: p.surfaceInset,
        error: CalmColors.error,
      ),
      cardTheme: CardThemeData(
        color: p.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(p.cardRadius),
          side: BorderSide(color: p.border, width: 1),
        ),
        margin: EdgeInsets.zero,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: p.textMain),
        titleTextStyle: TextStyle(
          color: p.textMain,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.4,
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: p.border, width: 1),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: p.surface,
        elevation: 0,
        indicatorColor: p.primaryTint,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return IconThemeData(color: p.primary);
          }
          return IconThemeData(color: p.textMuted);
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return TextStyle(
              color: p.primary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            );
          }
          return TextStyle(
            color: p.textMuted,
            fontSize: 12,
            fontWeight: FontWeight.w500,
          );
        }),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.surfaceInset,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: p.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: p.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: p.primary, width: 1.5),
        ),
      ),
      textTheme: textTheme,
      sliderTheme: SliderThemeData(
        activeTrackColor: p.primary,
        inactiveTrackColor: p.border,
        thumbColor: p.primary,
        overlayColor: p.primary.withValues(alpha: 0.16),
        trackHeight: 4,
        tickMarkShape: SliderTickMarkShape.noTickMark,
      ),
      dividerTheme: DividerThemeData(
        color: p.border,
        thickness: 1,
        space: 1,
      ),
    );
  }
}
