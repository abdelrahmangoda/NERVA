import 'package:flutter/material.dart';

/// Every app-specific colour. Screens read these through `context.palette`.
@immutable
class VitaPalette extends ThemeExtension<VitaPalette> {
  const VitaPalette({
    required this.background,
    required this.card,
    required this.cardAlt,
    required this.border,
    required this.text,
    required this.muted,
    required this.accent,
    required this.heartRate,
    required this.spo2,
    required this.activity,
    required this.battery,
    required this.gyro,
    required this.axisX,
    required this.axisY,
    required this.axisZ,
    required this.success,
    required this.warning,
    required this.danger,
    required this.emergencyFill,
    required this.shadow,
  });

  static const night = VitaPalette(
    background: Color(0xFF000000),
    card: Color(0xFF121213),
    cardAlt: Color(0xFF1B1B1F),
    border: Color(0xFF2B2B30),
    text: Color(0xFFF4F3F7),
    muted: Color(0xFFB1AEB9),
    accent: Color(0xFFC4B3F3),
    heartRate: Color(0xFFC4B3F3),
    spo2: Color(0xFF86D6E8),
    activity: Color(0xFF9BDDBB),
    battery: Color(0xFFE8D48B),
    gyro: Color(0xFFC4B3F3),
    axisX: Color(0xFF86D6E8),
    axisY: Color(0xFFC4B3F3),
    axisZ: Color(0xFFE8D48B),
    success: Color(0xFF9BDDBB),
    warning: Color(0xFFE8D48B),
    danger: Color(0xFFFF6B73),
    emergencyFill: Color(0xFFC81E36),
    shadow: Color(0x00000000),
  );

  static const day = VitaPalette(
    background: Color(0xFFF9FBFA),
    card: Color(0xFFF0F8F4),
    cardAlt: Color(0xFFE2F2EA),
    border: Color(0xFFD2E6DC),
    text: Color(0xFF10302A),
    muted: Color(0xFF4A655E),
    accent: Color(0xFF0B6B61),
    heartRate: Color(0xFF6247B0),
    spo2: Color(0xFF006E86),
    activity: Color(0xFF08754A),
    battery: Color(0xFF7F5E00),
    gyro: Color(0xFF6247B0),
    axisX: Color(0xFF006E86),
    axisY: Color(0xFF6247B0),
    axisZ: Color(0xFF9A6A00),
    success: Color(0xFF08754A),
    warning: Color(0xFF7F5E00),
    danger: Color(0xFFB3122E),
    emergencyFill: Color(0xFFC1121F),
    shadow: Color(0x1A10302A),
  );

  final Color background;
  final Color card;
  final Color cardAlt;
  final Color border;
  final Color text;
  final Color muted;
  final Color accent;
  final Color heartRate;
  final Color spo2;
  final Color activity;
  final Color battery;
  final Color gyro;
  final Color axisX;
  final Color axisY;
  final Color axisZ;
  final Color success;
  final Color warning;

  /// Emergency red for text and icons.
  final Color danger;

  /// Emergency red for filled buttons with white text.
  final Color emergencyFill;
  final Color shadow;

  @override
  VitaPalette copyWith() => this;

  @override
  VitaPalette lerp(VitaPalette? other, double t) {
    if (other == null) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return VitaPalette(
      background: mix(background, other.background),
      card: mix(card, other.card),
      cardAlt: mix(cardAlt, other.cardAlt),
      border: mix(border, other.border),
      text: mix(text, other.text),
      muted: mix(muted, other.muted),
      accent: mix(accent, other.accent),
      heartRate: mix(heartRate, other.heartRate),
      spo2: mix(spo2, other.spo2),
      activity: mix(activity, other.activity),
      battery: mix(battery, other.battery),
      gyro: mix(gyro, other.gyro),
      axisX: mix(axisX, other.axisX),
      axisY: mix(axisY, other.axisY),
      axisZ: mix(axisZ, other.axisZ),
      success: mix(success, other.success),
      warning: mix(warning, other.warning),
      danger: mix(danger, other.danger),
      emergencyFill: mix(emergencyFill, other.emergencyFill),
      shadow: mix(shadow, other.shadow),
    );
  }
}

extension VitaThemeContext on BuildContext {
  VitaPalette get palette => Theme.of(this).extension<VitaPalette>()!;
}

/// Component styles for both modes.
class AppTheme {
  static final ThemeData light = _build(Brightness.light, VitaPalette.day);
  static final ThemeData dark = _build(Brightness.dark, VitaPalette.night);

  static ThemeData _build(Brightness brightness, VitaPalette palette) {
    final isDark = brightness == Brightness.dark;
    final onAccent = isDark ? const Color(0xFF221535) : const Color(0xFFFFFFFF);
    final scheme =
        ColorScheme.fromSeed(
          seedColor: palette.accent,
          brightness: brightness,
        ).copyWith(
          primary: palette.accent,
          onPrimary: onAccent,
          secondary: palette.battery,
          secondaryContainer: isDark
              ? const Color(0xFF2E2843)
              : const Color(0xFFD5EFE3),
          onSecondaryContainer: palette.text,
          surface: palette.card,
          onSurface: palette.text,
          onSurfaceVariant: palette.muted,
          outline: palette.muted,
          outlineVariant: palette.border,
          error: palette.danger,
        );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: palette.background,
      dividerColor: palette.border,
      extensions: [palette],
      appBarTheme: AppBarTheme(
        backgroundColor: palette.background,
        foregroundColor: palette.text,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: palette.card,
        indicatorColor: scheme.secondaryContainer,
        elevation: 0,
      ),
      dividerTheme: DividerThemeData(color: palette.border),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
