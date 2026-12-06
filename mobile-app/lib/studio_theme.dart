// SoundForge EQ — Copyright (c) 2026 Tausifonly001 — All Rights Reserved.
import 'package:flutter/material.dart';

enum StudioThemeMode {
  cyanSlate,
  amoledDark,
  daylightStudio,
}

extension StudioThemeModeMeta on StudioThemeMode {
  String get key => switch (this) {
        StudioThemeMode.cyanSlate => 'cyanSlate',
        StudioThemeMode.amoledDark => 'amoledDark',
        StudioThemeMode.daylightStudio => 'daylightStudio',
      };

  String get label => switch (this) {
        StudioThemeMode.cyanSlate => 'Cyan-Slate',
        StudioThemeMode.amoledDark => 'AMOLED',
        StudioThemeMode.daylightStudio => 'Daylight',
      };

  static StudioThemeMode fromKey(String? key) {
    return StudioThemeMode.values.firstWhere(
      (e) => e.key == key,
      orElse: () => StudioThemeMode.cyanSlate,
    );
  }
}

class StudioPalette {
  final StudioThemeMode mode;
  final bool isDark;
  final Color bgCanvas;
  final Color cardBg;
  final Color cardBgHi;
  final Color navBg;
  final Color sliderSlotBg;
  final Color sliderTrackBg;
  final Color borderLine;
  final Color textPrimary;
  final Color textMuted;
  final Color cyanAccent;
  final Color skyAccent;
  final Color indigoAccent;
  final Color amberWarn;
  final Color coralPeak;
  final Color emeraldOk;

  const StudioPalette({
    required this.mode,
    required this.isDark,
    required this.bgCanvas,
    required this.cardBg,
    required this.cardBgHi,
    required this.navBg,
    required this.sliderSlotBg,
    required this.sliderTrackBg,
    required this.borderLine,
    required this.textPrimary,
    required this.textMuted,
    required this.cyanAccent,
    required this.skyAccent,
    required this.indigoAccent,
    required this.amberWarn,
    required this.coralPeak,
    required this.emeraldOk,
  });

  static const StudioPalette cyanSlate = StudioPalette(
    mode: StudioThemeMode.cyanSlate,
    isDark: true,
    bgCanvas: Color(0xFF090B10),
    cardBg: Color(0xFF111520),
    cardBgHi: Color(0xFF171D2B),
    navBg: Color(0xFF0C0F17),
    sliderSlotBg: Color(0xFF191E2A),
    sliderTrackBg: Color(0xFF1E2433),
    borderLine: Color(0xFF232A3B),
    textPrimary: Color(0xFFF1F5F9),
    textMuted: Color(0xFF94A3B8),
    cyanAccent: Color(0xFF2DD4BF),
    skyAccent: Color(0xFF38BDF8),
    indigoAccent: Color(0xFF818CF8),
    amberWarn: Color(0xFFFBBF24),
    coralPeak: Color(0xFFFB7185),
    emeraldOk: Color(0xFF34D399),
  );

  static const StudioPalette amoledDark = StudioPalette(
    mode: StudioThemeMode.amoledDark,
    isDark: true,
    bgCanvas: Color(0xFF000000),
    cardBg: Color(0xFF080A0F),
    cardBgHi: Color(0xFF10131C),
    navBg: Color(0xFF030407),
    sliderSlotBg: Color(0xFF11151F),
    sliderTrackBg: Color(0xFF171C28),
    borderLine: Color(0xFF1E2432),
    textPrimary: Color(0xFFF8FAFC),
    textMuted: Color(0xFF94A3B8),
    cyanAccent: Color(0xFF2DD4BF),
    skyAccent: Color(0xFF38BDF8),
    indigoAccent: Color(0xFF818CF8),
    amberWarn: Color(0xFFFBBF24),
    coralPeak: Color(0xFFFB7185),
    emeraldOk: Color(0xFF34D399),
  );

  static const StudioPalette daylightStudio = StudioPalette(
    mode: StudioThemeMode.daylightStudio,
    isDark: false,
    bgCanvas: Color(0xFFF4F6FA),
    cardBg: Color(0xFFFFFFFF),
    cardBgHi: Color(0xFFF9FBFF),
    navBg: Color(0xFFEDF1F7),
    sliderSlotBg: Color(0xFFE7ECF4),
    sliderTrackBg: Color(0xFFD5DEE9),
    borderLine: Color(0xFFD0D8E5),
    textPrimary: Color(0xFF0F172A),
    textMuted: Color(0xFF475569),
    cyanAccent: Color(0xFF0D9488),
    skyAccent: Color(0xFF0284C7),
    indigoAccent: Color(0xFF4F46E5),
    amberWarn: Color(0xFFD97706),
    coralPeak: Color(0xFFE11D48),
    emeraldOk: Color(0xFF059669),
  );

  static StudioPalette forMode(StudioThemeMode mode) => switch (mode) {
        StudioThemeMode.cyanSlate => cyanSlate,
        StudioThemeMode.amoledDark => amoledDark,
        StudioThemeMode.daylightStudio => daylightStudio,
      };

  static StudioPalette of(BuildContext context) {
    final theme = Theme.of(context);
    if (theme.brightness == Brightness.light) return daylightStudio;
    if (theme.scaffoldBackgroundColor.toARGB32() == 0xFF000000) return amoledDark;
    return cyanSlate;
  }

  ThemeData toThemeData() {
    final base = isDark ? ThemeData.dark(useMaterial3: true) : ThemeData.light(useMaterial3: true);
    final scheme = isDark
        ? ColorScheme.dark(
            primary: cyanAccent,
            onPrimary: bgCanvas,
            secondary: skyAccent,
            onSecondary: bgCanvas,
            surface: cardBg,
            onSurface: textPrimary,
          )
        : ColorScheme.light(
            primary: cyanAccent,
            onPrimary: Colors.white,
            secondary: skyAccent,
            onSecondary: Colors.white,
            surface: cardBg,
            onSurface: textPrimary,
          );
    return base.copyWith(
      scaffoldBackgroundColor: bgCanvas,
      colorScheme: scheme,
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? (isDark ? bgCanvas : Colors.white) : textMuted,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? cyanAccent : sliderTrackBg,
        ),
      ),
    );
  }
}

TextStyle studioMonoStyle({
  required double fontSize,
  required Color color,
  FontWeight fontWeight = FontWeight.w700,
  TextDecoration? decoration,
}) {
  return TextStyle(
    fontFamily: 'monospace',
    fontFeatures: const [FontFeature.tabularFigures()],
    fontSize: fontSize,
    fontWeight: fontWeight,
    color: color,
    decoration: decoration,
  );
}
