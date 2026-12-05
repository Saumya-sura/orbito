import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'color_palette.dart';

class CalmTheme {
  static ThemeData get lightTheme {
    final textTheme = GoogleFonts.plusJakartaSansTextTheme(ThemeData.light().textTheme).apply(
      bodyColor: CalmColors.lightTextMain,
      displayColor: CalmColors.lightTextMain,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: CalmColors.lightBg,
      colorScheme: const ColorScheme.light(
        primary: CalmColors.lightPrimary,
        onPrimary: Colors.white,
        primaryContainer: CalmColors.lightPrimaryTint,
        onPrimaryContainer: CalmColors.lightPrimary,
        secondary: CalmColors.lightSecondary,
        surface: CalmColors.lightSurface,
        onSurface: CalmColors.lightTextMain,
        outline: CalmColors.lightBorder,
        outlineVariant: CalmColors.lightSurfaceInset,
        error: CalmColors.error,
      ),
      cardTheme: CardThemeData(
        color: CalmColors.lightSurface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: CalmColors.lightBorder, width: 1),
        ),
        margin: EdgeInsets.zero,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: CalmColors.lightBg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: CalmColors.lightTextMain),
        titleTextStyle: TextStyle(
          color: CalmColors.lightTextMain,
          fontSize: 20,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.3,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: CalmColors.lightSurface,
        elevation: 0,
        indicatorColor: CalmColors.lightPrimaryTint,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const IconThemeData(color: CalmColors.lightPrimary);
          }
          return const IconThemeData(color: CalmColors.lightTextMuted);
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const TextStyle(
              color: CalmColors.lightPrimary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            );
          }
          return const TextStyle(
            color: CalmColors.lightTextMuted,
            fontSize: 12,
            fontWeight: FontWeight.w500,
          );
        }),
      ),
      textTheme: textTheme,
      sliderTheme: SliderThemeData(
        activeTrackColor: CalmColors.lightPrimary,
        inactiveTrackColor: CalmColors.lightBorder,
        thumbColor: CalmColors.lightPrimary,
        overlayColor: CalmColors.lightPrimary.withValues(alpha: 0.14),
        trackHeight: 4,
        tickMarkShape: SliderTickMarkShape.noTickMark,
      ),
      dividerTheme: const DividerThemeData(
        color: CalmColors.lightBorder,
        thickness: 1,
        space: 1,
      ),
    );
  }

  static ThemeData get darkTheme {
    final textTheme = GoogleFonts.plusJakartaSansTextTheme(ThemeData.dark().textTheme).apply(
      bodyColor: CalmColors.darkTextMain,
      displayColor: CalmColors.darkTextMain,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: CalmColors.darkBg,
      colorScheme: const ColorScheme.dark(
        primary: CalmColors.darkPrimary,
        onPrimary: Colors.black,
        primaryContainer: CalmColors.darkPrimaryTint,
        onPrimaryContainer: CalmColors.darkPrimary,
        secondary: CalmColors.darkSecondary,
        surface: CalmColors.darkSurface,
        onSurface: CalmColors.darkTextMain,
        outline: CalmColors.darkBorder,
        outlineVariant: CalmColors.darkSurfaceInset,
        error: CalmColors.error,
      ),
      cardTheme: CardThemeData(
        color: CalmColors.darkSurface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: CalmColors.darkBorder, width: 1),
        ),
        margin: EdgeInsets.zero,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: CalmColors.darkBg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: CalmColors.darkTextMain),
        titleTextStyle: TextStyle(
          color: CalmColors.darkTextMain,
          fontSize: 20,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.3,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: CalmColors.darkSurface,
        elevation: 0,
        indicatorColor: CalmColors.darkPrimaryTint,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const IconThemeData(color: CalmColors.darkPrimary);
          }
          return const IconThemeData(color: CalmColors.darkTextMuted);
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const TextStyle(
              color: CalmColors.darkPrimary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            );
          }
          return const TextStyle(
            color: CalmColors.darkTextMuted,
            fontSize: 12,
            fontWeight: FontWeight.w500,
          );
        }),
      ),
      textTheme: textTheme,
      sliderTheme: SliderThemeData(
        activeTrackColor: CalmColors.darkPrimary,
        inactiveTrackColor: const Color(0xFF333D35),
        thumbColor: CalmColors.darkPrimary,
        overlayColor: CalmColors.darkPrimary.withValues(alpha: 0.16),
        trackHeight: 4,
        tickMarkShape: SliderTickMarkShape.noTickMark,
      ),
      dividerTheme: const DividerThemeData(
        color: CalmColors.darkBorder,
        thickness: 1,
        space: 1,
      ),
    );
  }
}
