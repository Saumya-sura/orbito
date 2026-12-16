import 'package:flutter/material.dart';

/// All selectable visual identities in Orbito.
/// Option 3 (Vision Spatial Glass) is the default theme; Options 4–12 can be switched in Settings.
enum OrbitoVisualTheme {
  spatial(
    optionNumber: 3,
    title: 'Vision Spatial Glass',
    subtitle: 'Frosted midnight-navy glass & aurora cyan/indigo glow',
    badge: 'Default',
    darkDefault: true,
  ),
  obsidian(
    optionNumber: 4,
    title: 'Oura Bio-Telemetry',
    subtitle: 'OLED charcoal with bioluminescent teal & solar amber rings',
    badge: 'Telemetry',
    darkDefault: true,
  ),
  amie(
    optionNumber: 5,
    title: 'Amie Crisp Bento',
    subtitle: 'High-contrast clean canvas with coral & royal violet blocks',
    badge: 'Bento',
    darkDefault: false,
  ),
  forest2(
    optionNumber: 6,
    title: 'Kinetic Forest 2.0',
    subtitle: 'Refined forest sage & warm amber bento evolution',
    badge: 'Heritage',
    darkDefault: false,
  ),
  eclipse(
    optionNumber: 7,
    title: 'Eclipse Smoked Glass',
    subtitle: 'Pure carbon OLED with platinum rims & glacier ice-blue',
    badge: 'Stealth OLED',
    darkDefault: true,
  ),
  nordic(
    optionNumber: 8,
    title: 'Nordic Aurora Slate',
    subtitle: 'Frosted arctic slate & northern-lights mint telemetry',
    badge: 'Opt 3 × 4',
    darkDefault: true,
  ),
  amethyst(
    optionNumber: 9,
    title: 'Amethyst Nebula Glass',
    subtitle: 'Smoky cosmic violet glass with lavender & rose highlights',
    badge: 'Nebula',
    darkDefault: true,
  ),
  solaris(
    optionNumber: 10,
    title: 'Solaris Ember OLED',
    subtitle: 'True pitch OLED black with warm titanium & golden amber',
    badge: 'Low-Blue OLED',
    darkDefault: true,
  ),
  cobalt(
    optionNumber: 11,
    title: 'Cobalt HUD Telemetry',
    subtitle: 'Midnight sapphire glass with electric cobalt & emerald',
    badge: 'Cockpit',
    darkDefault: true,
  ),
  pineNocturne(
    optionNumber: 12,
    title: 'Pine Nocturne OLED',
    subtitle: 'Deep emerald OLED with luminous sage rings & warm gold',
    badge: 'Orbito OLED',
    darkDefault: true,
  );

  final int optionNumber;
  final String title;
  final String subtitle;
  final String badge;
  final bool darkDefault;

  const OrbitoVisualTheme({
    required this.optionNumber,
    required this.title,
    required this.subtitle,
    required this.badge,
    required this.darkDefault,
  });

  static OrbitoVisualTheme fromString(String? raw) {
    if (raw == null || raw.isEmpty) return OrbitoVisualTheme.spatial;
    for (final v in OrbitoVisualTheme.values) {
      if (v.name == raw || 'option_${v.optionNumber}' == raw) {
        return v;
      }
    }
    return OrbitoVisualTheme.spatial;
  }
}

class OrbitoModePalette {
  final Color bg;
  final Color surface;
  final Color glassSurface;
  final Color surfaceInset;
  final Color sidebar;
  final Color border;
  final Color specularRim;
  final Color primary;
  final Color onPrimary;
  final Color primaryTint;
  final Color secondary;
  final Color lavender;
  final Color textMain;
  final Color textMuted;
  final Color glowStart;
  final Color glowEnd;
  final bool usesGlass;
  final double cardRadius;
  final double pillRadius;

  const OrbitoModePalette({
    required this.bg,
    required this.surface,
    required this.glassSurface,
    required this.surfaceInset,
    required this.sidebar,
    required this.border,
    required this.specularRim,
    required this.primary,
    required this.onPrimary,
    required this.primaryTint,
    required this.secondary,
    required this.lavender,
    required this.textMain,
    required this.textMuted,
    required this.glowStart,
    required this.glowEnd,
    this.usesGlass = false,
    this.cardRadius = 20,
    this.pillRadius = 999,
  });
}

class OrbitoThemePreset {
  final OrbitoVisualTheme theme;
  final OrbitoModePalette light;
  final OrbitoModePalette dark;

  const OrbitoThemePreset({
    required this.theme,
    required this.light,
    required this.dark,
  });
}

/// ThemeExtension exposing the active visual preset's rich tokens to every widget via `context.orbitoTheme`.
class OrbitoThemeSpec extends ThemeExtension<OrbitoThemeSpec> {
  final OrbitoVisualTheme visualTheme;
  final OrbitoModePalette palette;
  final bool isDark;

  const OrbitoThemeSpec({
    required this.visualTheme,
    required this.palette,
    required this.isDark,
  });

  @override
  OrbitoThemeSpec copyWith({
    OrbitoVisualTheme? visualTheme,
    OrbitoModePalette? palette,
    bool? isDark,
  }) {
    return OrbitoThemeSpec(
      visualTheme: visualTheme ?? this.visualTheme,
      palette: palette ?? this.palette,
      isDark: isDark ?? this.isDark,
    );
  }

  @override
  OrbitoThemeSpec lerp(covariant ThemeExtension<OrbitoThemeSpec>? other, double t) {
    if (other is! OrbitoThemeSpec) return this;
    return t < 0.5 ? this : other;
  }
}

extension OrbitoThemeContextExt on BuildContext {
  OrbitoThemeSpec get orbitoTheme {
    final ext = Theme.of(this).extension<OrbitoThemeSpec>();
    if (ext != null) return ext;
    final dark = Theme.of(this).brightness == Brightness.dark;
    final preset = OrbitoThemePalettes.activePreset;
    return OrbitoThemeSpec(
      visualTheme: preset.theme,
      palette: dark ? preset.dark : preset.light,
      isDark: dark,
    );
  }
}

class OrbitoThemePalettes {
  static OrbitoVisualTheme _activeTheme = OrbitoVisualTheme.spatial;

  static OrbitoVisualTheme get activeTheme => _activeTheme;
  static OrbitoThemePreset get activePreset => forTheme(_activeTheme);

  static void setActiveTheme(OrbitoVisualTheme theme) {
    _activeTheme = theme;
  }

  static const Map<OrbitoVisualTheme, OrbitoThemePreset> _presets = {
    // Option 3 (DEFAULT): Vision Spatial Glass
    OrbitoVisualTheme.spatial: OrbitoThemePreset(
      theme: OrbitoVisualTheme.spatial,
      light: OrbitoModePalette(
        bg: Color(0xFFEEF3F9),
        surface: Color(0xFFFDFEFF),
        glassSurface: Color(0xD9FFFFFF),
        surfaceInset: Color(0xFFE3ECF6),
        sidebar: Color(0xFFF2F6FC),
        border: Color(0xFFBBD0E8),
        specularRim: Color(0xCCFFFFFF),
        primary: Color(0xFF2563EB),
        onPrimary: Colors.white,
        primaryTint: Color(0x1F2563EB),
        secondary: Color(0xFF06B6D4),
        lavender: Color(0xFF6366F1),
        textMain: Color(0xFF0F172A),
        textMuted: Color(0xFF53627A),
        glowStart: Color(0x2806B6D4),
        glowEnd: Color(0x182563EB),
        usesGlass: true,
        cardRadius: 22,
      ),
      dark: OrbitoModePalette(
        bg: Color(0xFF090E1A),
        surface: Color(0xFF141D31),
        glassSurface: Color(0xBF141D31),
        surfaceInset: Color(0xFF1D2A44),
        sidebar: Color(0xFF0D1424),
        border: Color(0x387498E0),
        specularRim: Color(0x38BAE6FD),
        primary: Color(0xFF38BDF8),
        onPrimary: Color(0xFF07131E),
        primaryTint: Color(0x2638BDF8),
        secondary: Color(0xFF818CF8),
        lavender: Color(0xFFA5B4FC),
        textMain: Color(0xFFF1F5F9),
        textMuted: Color(0xFF94A3B8),
        glowStart: Color(0x3038BDF8),
        glowEnd: Color(0x22818CF8),
        usesGlass: true,
        cardRadius: 22,
      ),
    ),

    // Option 4: Oura Bio-Telemetry
    OrbitoVisualTheme.obsidian: OrbitoThemePreset(
      theme: OrbitoVisualTheme.obsidian,
      light: OrbitoModePalette(
        bg: Color(0xFFF3F6F6),
        surface: Color(0xFFFFFFFF),
        glassSurface: Color(0xEAFFFFFF),
        surfaceInset: Color(0xFFE8EFEF),
        sidebar: Color(0xFFECF2F2),
        border: Color(0xFFD5E2E1),
        specularRim: Color(0x88FFFFFF),
        primary: Color(0xFF0D9488),
        onPrimary: Colors.white,
        primaryTint: Color(0x1F0D9488),
        secondary: Color(0xFFD97706),
        lavender: Color(0xFF64748B),
        textMain: Color(0xFF0E1A1A),
        textMuted: Color(0xFF576C6B),
        glowStart: Color(0x220D9488),
        glowEnd: Color(0x14D97706),
        cardRadius: 22,
      ),
      dark: OrbitoModePalette(
        bg: Color(0xFF080B0F),
        surface: Color(0xFF11161E),
        glassSurface: Color(0xD811161E),
        surfaceInset: Color(0xFF19212C),
        sidebar: Color(0xFF0C1016),
        border: Color(0xFF222C3A),
        specularRim: Color(0x2E2DD4BF),
        primary: Color(0xFF2DD4BF),
        onPrimary: Color(0xFF05221F),
        primaryTint: Color(0x242DD4BF),
        secondary: Color(0xFFF59E0B),
        lavender: Color(0xFF94A3B8),
        textMain: Color(0xFFECF3F3),
        textMuted: Color(0xFF8798AA),
        glowStart: Color(0x2E2DD4BF),
        glowEnd: Color(0x16F59E0B),
        usesGlass: true,
        cardRadius: 22,
      ),
    ),

    // Option 5: Amie Crisp Bento
    OrbitoVisualTheme.amie: OrbitoThemePreset(
      theme: OrbitoVisualTheme.amie,
      light: OrbitoModePalette(
        bg: Color(0xFFFAFAFC),
        surface: Color(0xFFFFFFFF),
        glassSurface: Color(0xF5FFFFFF),
        surfaceInset: Color(0xFFF2F3F8),
        sidebar: Color(0xFFFFFFFF),
        border: Color(0xFFE5E7EE),
        specularRim: Color(0xAAFFFFFF),
        primary: Color(0xFFFF4F5E),
        onPrimary: Colors.white,
        primaryTint: Color(0x1AFF4F5E),
        secondary: Color(0xFF6D28D9),
        lavender: Color(0xFF8B5CF6),
        textMain: Color(0xFF14151A),
        textMuted: Color(0xFF6C707E),
        glowStart: Color(0x18FF4F5E),
        glowEnd: Color(0x146D28D9),
        cardRadius: 18,
      ),
      dark: OrbitoModePalette(
        bg: Color(0xFF0E0F13),
        surface: Color(0xFF171920),
        glassSurface: Color(0xE0171920),
        surfaceInset: Color(0xFF21242E),
        sidebar: Color(0xFF121318),
        border: Color(0xFF2B2F3C),
        specularRim: Color(0x2EFF6B78),
        primary: Color(0xFFFF6B78),
        onPrimary: Color(0xFF1A0709),
        primaryTint: Color(0x26FF6B78),
        secondary: Color(0xFFA78BFA),
        lavender: Color(0xFFA78BFA),
        textMain: Color(0xFFF7F8FC),
        textMuted: Color(0xFF9499AB),
        glowStart: Color(0x24FF6B78),
        glowEnd: Color(0x1CA78BFA),
        cardRadius: 18,
      ),
    ),

    // Option 6: Kinetic Forest 2.0
    OrbitoVisualTheme.forest2: OrbitoThemePreset(
      theme: OrbitoVisualTheme.forest2,
      light: OrbitoModePalette(
        bg: Color(0xFFF6F4EF),
        surface: Color(0xFFFFFFFF),
        glassSurface: Color(0xF0FFFFFF),
        surfaceInset: Color(0xFFEEEAE1),
        sidebar: Color(0xFFF0ECE3),
        border: Color(0xFFE2DDD2),
        specularRim: Color(0x99FFFFFF),
        primary: Color(0xFF2F523B),
        onPrimary: Colors.white,
        primaryTint: Color(0x1C2F523B),
        secondary: Color(0xFFC47B2B),
        lavender: Color(0xFF7C758F),
        textMain: Color(0xFF191D1A),
        textMuted: Color(0xFF616963),
        glowStart: Color(0x1C2F523B),
        glowEnd: Color(0x12C47B2B),
        cardRadius: 20,
      ),
      dark: OrbitoModePalette(
        bg: Color(0xFF101412),
        surface: Color(0xFF171D1A),
        glassSurface: Color(0xDC171D1A),
        surfaceInset: Color(0xFF202824),
        sidebar: Color(0xFF131815),
        border: Color(0xFF2B3530),
        specularRim: Color(0x2C86B696),
        primary: Color(0xFF86B696),
        onPrimary: Color(0xFF0D1710),
        primaryTint: Color(0x2686B696),
        secondary: Color(0xFFE3A458),
        lavender: Color(0xFFA59EC0),
        textMain: Color(0xFFECF0ED),
        textMuted: Color(0xFF939E97),
        glowStart: Color(0x2486B696),
        glowEnd: Color(0x16E3A458),
        usesGlass: true,
        cardRadius: 20,
      ),
    ),

    // Option 7: Eclipse Smoked Glass
    OrbitoVisualTheme.eclipse: OrbitoThemePreset(
      theme: OrbitoVisualTheme.eclipse,
      light: OrbitoModePalette(
        bg: Color(0xFFF4F5F7),
        surface: Color(0xFFFFFFFF),
        glassSurface: Color(0xEBFFFFFF),
        surfaceInset: Color(0xFFEAECEF),
        sidebar: Color(0xFFF0F1F4),
        border: Color(0xFFDCE0E6),
        specularRim: Color(0xCCFFFFFF),
        primary: Color(0xFF18181B),
        onPrimary: Colors.white,
        primaryTint: Color(0x1418181B),
        secondary: Color(0xFF0284C7),
        lavender: Color(0xFF64748B),
        textMain: Color(0xFF0F1115),
        textMuted: Color(0xFF5D6470),
        glowStart: Color(0x120F172A),
        glowEnd: Color(0x100284C7),
        usesGlass: true,
        cardRadius: 18,
      ),
      dark: OrbitoModePalette(
        bg: Color(0xFF060709),
        surface: Color(0xFF14161B),
        glassSurface: Color(0xCC14161B),
        surfaceInset: Color(0xFF1E2129),
        sidebar: Color(0xFF0B0C10),
        border: Color(0x1FFFFFFF),
        specularRim: Color(0x36FFFFFF),
        primary: Color(0xFF93C5FD),
        onPrimary: Color(0xFF08111F),
        primaryTint: Color(0x2493C5FD),
        secondary: Color(0xFFE2E8F0),
        lavender: Color(0xFFCBD5E1),
        textMain: Color(0xFFF4F6FA),
        textMuted: Color(0xFF8D95A5),
        glowStart: Color(0x1DE2E8F0),
        glowEnd: Color(0x1A93C5FD),
        usesGlass: true,
        cardRadius: 18,
      ),
    ),

    // Option 8: Nordic Aurora Slate
    OrbitoVisualTheme.nordic: OrbitoThemePreset(
      theme: OrbitoVisualTheme.nordic,
      light: OrbitoModePalette(
        bg: Color(0xFFEFF6F6),
        surface: Color(0xFFFFFFFF),
        glassSurface: Color(0xD8FFFFFF),
        surfaceInset: Color(0xFFE2EFEF),
        sidebar: Color(0xFFE8F2F2),
        border: Color(0xFFC9E1E0),
        specularRim: Color(0xCCFFFFFF),
        primary: Color(0xFF0D9488),
        onPrimary: Colors.white,
        primaryTint: Color(0x1F0D9488),
        secondary: Color(0xFF0284C7),
        lavender: Color(0xFF5E81AC),
        textMain: Color(0xFF0C1B1E),
        textMuted: Color(0xFF4E6B70),
        glowStart: Color(0x262EE6A6),
        glowEnd: Color(0x1838BDF8),
        usesGlass: true,
        cardRadius: 22,
      ),
      dark: OrbitoModePalette(
        bg: Color(0xFF060C10),
        surface: Color(0xFF0E1A22),
        glassSurface: Color(0xBE0E1A22),
        surfaceInset: Color(0xFF162833),
        sidebar: Color(0xFF091117),
        border: Color(0x3338BDF8),
        specularRim: Color(0x362EE6A6),
        primary: Color(0xFF2EE6A6),
        onPrimary: Color(0xFF041E16),
        primaryTint: Color(0x262EE6A6),
        secondary: Color(0xFF38BDF8),
        lavender: Color(0xFF7DD3FC),
        textMain: Color(0xFFECF7F7),
        textMuted: Color(0xFF84A3AC),
        glowStart: Color(0x322EE6A6),
        glowEnd: Color(0x2238BDF8),
        usesGlass: true,
        cardRadius: 22,
      ),
    ),

    // Option 9: Amethyst Nebula Glass
    OrbitoVisualTheme.amethyst: OrbitoThemePreset(
      theme: OrbitoVisualTheme.amethyst,
      light: OrbitoModePalette(
        bg: Color(0xFFF5F3FB),
        surface: Color(0xFFFFFFFF),
        glassSurface: Color(0xDEFFFFFF),
        surfaceInset: Color(0xFFEBE7F6),
        sidebar: Color(0xFFEFEBF8),
        border: Color(0xFFDDD6F0),
        specularRim: Color(0xCCFFFFFF),
        primary: Color(0xFF6D28D9),
        onPrimary: Colors.white,
        primaryTint: Color(0x1A6D28D9),
        secondary: Color(0xFFEC4899),
        lavender: Color(0xFF8B5CF6),
        textMain: Color(0xFF171326),
        textMuted: Color(0xFF665E80),
        glowStart: Color(0x228B5CF6),
        glowEnd: Color(0x14EC4899),
        usesGlass: true,
        cardRadius: 22,
      ),
      dark: OrbitoModePalette(
        bg: Color(0xFF080710),
        surface: Color(0xFF161226),
        glassSurface: Color(0xBD161226),
        surfaceInset: Color(0xFF211B38),
        sidebar: Color(0xFF0D0B18),
        border: Color(0x38A78BFA),
        specularRim: Color(0x38C4B5FD),
        primary: Color(0xFFA78BFA),
        onPrimary: Color(0xFF130929),
        primaryTint: Color(0x29A78BFA),
        secondary: Color(0xFFF472B6),
        lavender: Color(0xFFC4B5FD),
        textMain: Color(0xFFF2EFFB),
        textMuted: Color(0xFF9D95BD),
        glowStart: Color(0x36A78BFA),
        glowEnd: Color(0x1EF472B6),
        usesGlass: true,
        cardRadius: 22,
      ),
    ),

    // Option 10: Solaris Ember OLED
    OrbitoVisualTheme.solaris: OrbitoThemePreset(
      theme: OrbitoVisualTheme.solaris,
      light: OrbitoModePalette(
        bg: Color(0xFFFBF8F3),
        surface: Color(0xFFFFFFFF),
        glassSurface: Color(0xEDFFFFFF),
        surfaceInset: Color(0xFFF2ECE2),
        sidebar: Color(0xFFF6F1E9),
        border: Color(0xFFE5DCCB),
        specularRim: Color(0xAAFFFFFF),
        primary: Color(0xFFD97706),
        onPrimary: Colors.white,
        primaryTint: Color(0x1CD97706),
        secondary: Color(0xFFEA580C),
        lavender: Color(0xFFA16207),
        textMain: Color(0xFF1C1712),
        textMuted: Color(0xFF746758),
        glowStart: Color(0x22F59E0B),
        glowEnd: Color(0x14EA580C),
        cardRadius: 20,
      ),
      dark: OrbitoModePalette(
        bg: Color(0xFF050506),
        surface: Color(0xFF161412),
        glassSurface: Color(0xDA161412),
        surfaceInset: Color(0xFF221E1B),
        sidebar: Color(0xFF0B0A09),
        border: Color(0x33F59E0B),
        specularRim: Color(0x33FBBF24),
        primary: Color(0xFFF59E0B),
        onPrimary: Color(0xFF1A1002),
        primaryTint: Color(0x28F59E0B),
        secondary: Color(0xFFFB923C),
        lavender: Color(0xFFFCD34D),
        textMain: Color(0xFFF7F3EC),
        textMuted: Color(0xFFA39889),
        glowStart: Color(0x34F59E0B),
        glowEnd: Color(0x1AFB923C),
        usesGlass: true,
        cardRadius: 20,
      ),
    ),

    // Option 11: Cobalt HUD Telemetry
    OrbitoVisualTheme.cobalt: OrbitoThemePreset(
      theme: OrbitoVisualTheme.cobalt,
      light: OrbitoModePalette(
        bg: Color(0xFFF2F6FC),
        surface: Color(0xFFFFFFFF),
        glassSurface: Color(0xE0FFFFFF),
        surfaceInset: Color(0xFFE5ECF8),
        sidebar: Color(0xFFEAF0FA),
        border: Color(0xFFCFDDF2),
        specularRim: Color(0xCCFFFFFF),
        primary: Color(0xFF2563EB),
        onPrimary: Colors.white,
        primaryTint: Color(0x1A2563EB),
        secondary: Color(0xFF059669),
        lavender: Color(0xFF4F46E5),
        textMain: Color(0xFF0C1424),
        textMuted: Color(0xFF52637E),
        glowStart: Color(0x222563EB),
        glowEnd: Color(0x14059669),
        usesGlass: true,
        cardRadius: 18,
      ),
      dark: OrbitoModePalette(
        bg: Color(0xFF050912),
        surface: Color(0xFF0D1526),
        glassSurface: Color(0xC70D1526),
        surfaceInset: Color(0xFF15213A),
        sidebar: Color(0xFF080D19),
        border: Color(0x3860A5FA),
        specularRim: Color(0x3893C5FD),
        primary: Color(0xFF60A5FA),
        onPrimary: Color(0xFF041226),
        primaryTint: Color(0x2860A5FA),
        secondary: Color(0xFF34D399),
        lavender: Color(0xFF818CF8),
        textMain: Color(0xFFEEF4FF),
        textMuted: Color(0xFF889CC0),
        glowStart: Color(0x343B82F6),
        glowEnd: Color(0x1A34D399),
        usesGlass: true,
        cardRadius: 18,
      ),
    ),

    // Option 12: Pine Nocturne OLED
    OrbitoVisualTheme.pineNocturne: OrbitoThemePreset(
      theme: OrbitoVisualTheme.pineNocturne,
      light: OrbitoModePalette(
        bg: Color(0xFFF3F7F4),
        surface: Color(0xFFFFFFFF),
        glassSurface: Color(0xEBFFFFFF),
        surfaceInset: Color(0xFFE5EFE8),
        sidebar: Color(0xFFEBF3ED),
        border: Color(0xFFCFE0D4),
        specularRim: Color(0xCCFFFFFF),
        primary: Color(0xFF15803D),
        onPrimary: Colors.white,
        primaryTint: Color(0x1C15803D),
        secondary: Color(0xFFD97706),
        lavender: Color(0xFF6B7280),
        textMain: Color(0xFF0F1C14),
        textMuted: Color(0xFF536B5B),
        glowStart: Color(0x2216A34A),
        glowEnd: Color(0x12D97706),
        usesGlass: true,
        cardRadius: 22,
      ),
      dark: OrbitoModePalette(
        bg: Color(0xFF050A07),
        surface: Color(0xFF0D1912),
        glassSurface: Color(0xC20D1912),
        surfaceInset: Color(0xFF15271C),
        sidebar: Color(0xFF080F0B),
        border: Color(0x384ADE80),
        specularRim: Color(0x3486EFAC),
        primary: Color(0xFF4ADE80),
        onPrimary: Color(0xFF041C0C),
        primaryTint: Color(0x264ADE80),
        secondary: Color(0xFFFBBF24),
        lavender: Color(0xFF86EFAC),
        textMain: Color(0xFFECF5EF),
        textMuted: Color(0xFF88A693),
        glowStart: Color(0x304ADE80),
        glowEnd: Color(0x18FBBF24),
        usesGlass: true,
        cardRadius: 22,
      ),
    ),
  };

  static OrbitoThemePreset forTheme(OrbitoVisualTheme theme) {
    return _presets[theme] ?? _presets[OrbitoVisualTheme.spatial]!;
  }
}

/// Backward-compatible dynamic color bridge resolved from the active visual theme preset.
class CalmColors {
  static OrbitoThemePreset get _active => OrbitoThemePalettes.activePreset;

  static void setActiveTheme(OrbitoVisualTheme theme) {
    OrbitoThemePalettes.setActiveTheme(theme);
  }

  // Light Mode Dynamic Getters
  static Color get lightBg => _active.light.bg;
  static Color get lightSurface => _active.light.surface;
  static Color get lightSurfaceInset => _active.light.surfaceInset;
  static Color get lightBorder => _active.light.border;
  static Color get lightPrimary => _active.light.primary;
  static Color get lightPrimaryTint => _active.light.primaryTint;
  static Color get lightSecondary => _active.light.secondary;
  static Color get lightLavender => _active.light.lavender;
  static Color get lightTextMain => _active.light.textMain;
  static Color get lightText => lightTextMain;
  static Color get lightTextMuted => _active.light.textMuted;

  // Dark Mode Dynamic Getters
  static Color get darkBg => _active.dark.bg;
  static Color get darkSurface => _active.dark.surface;
  static Color get darkSurfaceInset => _active.dark.surfaceInset;
  static Color get darkBorder => _active.dark.border;
  static Color get darkPrimary => _active.dark.primary;
  static Color get darkPrimaryTint => _active.dark.primaryTint;
  static Color get darkSecondary => _active.dark.secondary;
  static Color get darkLavender => _active.dark.lavender;
  static Color get darkTextMain => _active.dark.textMain;
  static Color get darkText => darkTextMain;
  static Color get darkTextMuted => _active.dark.textMuted;

  // Status & Priority Accents (constant so chip decorators & TaskTile badges remain compile-time const safe)
  static const Color priorityLow = Color(0xFF7A827E);
  static const Color priorityMedium = Color(0xFF4C759A);
  static const Color priorityHigh = Color(0xFFC47B2B);
  static const Color priorityUrgent = Color(0xFFE11D48);

  static const Color success = Color(0xFF10B981);
  static const Color warning = Color(0xFFF59E0B);
  static const Color error = Color(0xFFEF4444);
}
