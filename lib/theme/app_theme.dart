import 'package:flutter/material.dart';

/// Design tokens and the Material theme used by the remote controller.
///
/// Every colour and radius the UI needs lives here so the three control
/// panels stay visually consistent.
class AppTheme {
  AppTheme._();

  static const background = Color(0xfffae9c7);
  static const surface = Color(0xfffffbf2);
  static const surfaceBorder = Color(0xffdbd7ca);
  static const surfaceElevated = Color(0xffeeeae1);
  static const panelInset = Color(0xfff4f0e7);
  static const driveAccent = Color(0xff224dce);
  static const armAccent = Color(0xffc9bdff);
  static const wedgeAccent = Color(0xff874b06);
  static const gold = Color(0xffffc53d);
  static const emergencyStop = Color(0xffc42d27);
  static const textPrimary = Color(0xff191d33);
  static const textSecondary = Color(0xff44485d);
  static const textMuted = Color(0xff5f6270);
  static const panelRadius = 30.0;
  static const controlRadius = 20.0;

  /// Family used for command/telemetry text.
  ///
  /// `monospace` only resolves to a real family on Android, so the fallbacks
  /// keep the log aligned on Windows, macOS and Linux as well.
  static const String monoFontFamily = 'monospace';
  static const List<String> monoFontFallback = <String>[
    'Consolas',
    'Courier New',
    'Menlo',
    'Roboto Mono',
  ];

  static const TextStyle panelTitleStyle = TextStyle(
    fontSize: 12.5,
    fontWeight: FontWeight.w800,
    color: textPrimary,
    letterSpacing: 1.1,
    height: 1.1,
  );

  static const TextStyle panelHintStyle = TextStyle(
    fontSize: 9,
    fontWeight: FontWeight.w600,
    color: textMuted,
    letterSpacing: 0.4,
    height: 1.1,
  );

  static const TextStyle captionStyle = TextStyle(
    fontSize: 10,
    fontWeight: FontWeight.w700,
    color: textSecondary,
    letterSpacing: 0.8,
    height: 1.1,
  );

  static const TextStyle monoStyle = TextStyle(
    fontFamily: monoFontFamily,
    fontFamilyFallback: monoFontFallback,
    fontSize: 12,
    height: 1.2,
  );

  static ThemeData get theme {
    final base = ThemeData(useMaterial3: true, colorSchemeSeed: driveAccent);

    return base.copyWith(
      scaffoldBackgroundColor: background,
      colorScheme: base.colorScheme.copyWith(
        primary: driveAccent,
        secondary: wedgeAccent,
        surface: surface,
        error: emergencyStop,
        onSurface: textPrimary,
      ),
      textTheme: base.textTheme.apply(
        bodyColor: textPrimary,
        displayColor: textPrimary,
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(panelRadius),
          side: const BorderSide(color: surfaceBorder, width: 1.2),
        ),
      ),
      sliderTheme: const SliderThemeData(
        trackShape: GappedSliderTrackShape(),
        thumbShape: HandleThumbShape(),
        thumbSize: WidgetStatePropertyAll(Size(4, 44)),
        trackHeight: 32,
        trackGap: 6,
        activeTrackColor: Color(0xFFCBB9FF),
        inactiveTrackColor: Color(0xff42455d),
        thumbColor: Color(0xFFE3D7FF),
        overlayColor: Color(0x28CBB9FF),
        overlayShape: RoundSliderOverlayShape(overlayRadius: 24),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(32),
          side: const BorderSide(color: surfaceBorder, width: 1.2),
        ),
      ),
      inputDecorationTheme: InputDecorationThemeData(
        isDense: true,
        filled: true,
        fillColor: panelInset,
        labelStyle: const TextStyle(fontSize: 12, color: textSecondary),
        hintStyle: const TextStyle(fontSize: 12, color: textMuted),
        floatingLabelStyle: const TextStyle(fontSize: 12, color: driveAccent),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 12,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: surfaceBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: surfaceBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: driveAccent, width: 1.6),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: surfaceElevated,
        contentTextStyle: const TextStyle(fontSize: 13, color: textPrimary),
        actionTextColor: driveAccent,
        behavior: SnackBarBehavior.floating,
        insetPadding: const EdgeInsets.all(12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: const BorderSide(color: surfaceBorder),
        ),
      ),
      tooltipTheme: TooltipThemeData(
        waitDuration: const Duration(milliseconds: 300),
        decoration: BoxDecoration(
          color: surfaceElevated,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: surfaceBorder),
        ),
        textStyle: const TextStyle(fontSize: 11, color: textPrimary),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: textSecondary,
          minimumSize: const Size(0, 34),
          padding: const EdgeInsets.symmetric(horizontal: 10),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          foregroundColor: Colors.white,
          backgroundColor: driveAccent,
          elevation: 2,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
      dividerTheme: const DividerThemeData(color: surfaceBorder, thickness: 1),
    );
  }
}
