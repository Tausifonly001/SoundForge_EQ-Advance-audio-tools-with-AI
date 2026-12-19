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

  Color get onAccent => isDark ? bgCanvas : Colors.white;

  Color get subtleSurface =>
      isDark ? Colors.white.withValues(alpha: 0.035) : Colors.black.withValues(alpha: 0.03);

  BoxDecoration cardDecoration({
    Color? borderColor,
    double radius = 18,
    bool elevated = false,
  }) {
    return BoxDecoration(
      borderRadius: BorderRadius.circular(radius),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: elevated ? [cardBgHi, cardBg] : [cardBg, cardBg],
      ),
      border: Border.all(color: borderColor ?? borderLine),
      boxShadow: isDark
          ? null
          : [
              BoxShadow(
                color: const Color(0xFF0F172A).withValues(alpha: 0.045),
                blurRadius: 12,
                offset: const Offset(0, 3),
              ),
            ],
    );
  }

  TextStyle get sectionLabelStyle => TextStyle(
        fontSize: 10.5,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.9,
        color: textMuted,
      );

  static const StudioPalette cyanSlate = StudioPalette(
    mode: StudioThemeMode.cyanSlate,
    isDark: true,
    bgCanvas: Color(0xFF090B10),
    cardBg: Color(0xFF111520),
    cardBgHi: Color(0xFF171D2B),
    navBg: Color(0xFF0C0F17),
    sliderSlotBg: Color(0xFF191E2A),
    sliderTrackBg: Color(0xFF202738),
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
    cardBg: Color(0xFF0A0C12),
    cardBgHi: Color(0xFF121620),
    navBg: Color(0xFF030407),
    sliderSlotBg: Color(0xFF11151F),
    sliderTrackBg: Color(0xFF1B2130),
    borderLine: Color(0xFF222938),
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
    bgCanvas: Color(0xFFF3F6FB),
    cardBg: Color(0xFFFFFFFF),
    cardBgHi: Color(0xFFF8FAFE),
    navBg: Color(0xFFFFFFFF),
    sliderSlotBg: Color(0xFFEAF0F7),
    sliderTrackBg: Color(0xFFD5DEE9),
    borderLine: Color(0xFFD7DFEB),
    textPrimary: Color(0xFF0F172A),
    textMuted: Color(0xFF526277),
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
            tertiary: indigoAccent,
            error: coralPeak,
            surface: cardBg,
            onSurface: textPrimary,
            outline: borderLine,
          )
        : ColorScheme.light(
            primary: cyanAccent,
            onPrimary: Colors.white,
            secondary: skyAccent,
            onSecondary: Colors.white,
            tertiary: indigoAccent,
            error: coralPeak,
            surface: cardBg,
            onSurface: textPrimary,
            outline: borderLine,
          );
    final inputBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: borderLine),
    );
    return base.copyWith(
      scaffoldBackgroundColor: bgCanvas,
      colorScheme: scheme,
      splashFactory: InkSparkle.splashFactory,
      dividerTheme: DividerThemeData(color: borderLine, thickness: 1, space: 1),
      navigationBarTheme: NavigationBarThemeData(
        height: 68,
        backgroundColor: navBg,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        indicatorColor: cyanAccent.withValues(alpha: isDark ? 0.16 : 0.14),
        indicatorShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final sel = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 22,
            color: sel ? cyanAccent : textMuted,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final sel = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11,
            fontWeight: sel ? FontWeight.w800 : FontWeight.w600,
            color: sel ? textPrimary : textMuted,
            letterSpacing: 0.1,
          );
        }),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? onAccent : textMuted,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? cyanAccent : sliderTrackBg,
        ),
        trackOutlineColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? Colors.transparent : borderLine,
        ),
        trackOutlineWidth: WidgetStateProperty.all(1.0),
      ),
      sliderTheme: base.sliderTheme.copyWith(
        activeTrackColor: cyanAccent,
        inactiveTrackColor: sliderTrackBg,
        thumbColor: isDark ? const Color(0xFFF1F5F9) : Colors.white,
        overlayColor: cyanAccent.withValues(alpha: 0.16),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: bgCanvas,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        hintStyle: TextStyle(color: textMuted.withValues(alpha: 0.8), fontSize: 12.5),
        labelStyle: TextStyle(color: textMuted, fontSize: 12.5),
        border: inputBorder,
        enabledBorder: inputBorder,
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: cyanAccent, width: 1.5),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: cardBg,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: borderLine),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: cardBg,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: textMuted.withValues(alpha: 0.45),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: cardBgHi,
        contentTextStyle: TextStyle(color: textPrimary, fontSize: 12.5, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: borderLine),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: cardBgHi,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: borderLine),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: cyanAccent,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: textPrimary,
          side: BorderSide(color: borderLine),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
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
