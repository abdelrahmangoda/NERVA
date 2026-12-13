import 'package:flutter/material.dart';

/// Corner radius of cards and of buttons and other controls.
const double kCardRadius = 20;
const double kControlRadius = 14;

/// Every app-specific colour. Screens read these through `context.palette`.
@immutable
class VitaPalette extends ThemeExtension<VitaPalette> {
  const VitaPalette({
    required this.background,
    required this.card,
    required this.cardAlt,
    required this.floating,
    required this.border,
    required this.text,
    required this.muted,
    required this.accent,
    required this.accentAlt,
    required this.onAccent,
    required this.selected,
    required this.heartRate,
    required this.spo2,
    required this.activity,
    required this.battery,
    required this.gyro,
    required this.axisX,
    required this.axisY,
    required this.axisZ,
    required this.danger,
    required this.warning,
    required this.success,
    required this.info,
    required this.unknown,
    required this.onSeverity,
    required this.emergencyFill,
    required this.emergencyPressed,
    required this.onEmergency,
    required this.shadow,
  });

  static const night = VitaPalette(
    background: Color(0xFF000000),
    card: Color(0xFF141416),
    cardAlt: Color(0xFF1C1C20),
    floating: Color(0xFF1C1C20),
    border: Color(0xFF2B2B30),
    text: Color(0xFFF5F5F7),
    muted: Color(0xFFA1A1AA),
    accent: Color(0xFFC4B5FD),
    accentAlt: Color(0xFF67D5E8),
    onAccent: Color(0xFF1E1533),
    selected: Color(0xFF2A2542),
    heartRate: Color(0xFFC4B5FD),
    spo2: Color(0xFF67D5E8),
    activity: Color(0xFF6EE7B7),
    battery: Color(0xFFFDE68A),
    gyro: Color(0xFFC4B5FD),
    axisX: Color(0xFF67D5E8),
    axisY: Color(0xFFC4B5FD),
    axisZ: Color(0xFFFBBF24),
    danger: Color(0xFFFF5252),
    warning: Color(0xFFFBBF24),
    success: Color(0xFF34D399),
    info: Color(0xFF60A5FA),
    unknown: Color(0xFFA1A1AA),
    onSeverity: Color(0xFF141416),
    emergencyFill: Color(0xFFDC2626),
    emergencyPressed: Color(0xFFB91C1C),
    onEmergency: Color(0xFFFFFFFF),
    shadow: Color(0x99000000),
  );

  static const day = VitaPalette(
    background: Color(0xFFF7FAF8),
    card: Color(0xFFFFFFFF),
    cardAlt: Color(0xFFEAF5EF),
    floating: Color(0xFFFFFFFF),
    border: Color(0xFFDCE7E1),
    text: Color(0xFF14251E),
    muted: Color(0xFF64766D),
    accent: Color(0xFF047857),
    accentAlt: Color(0xFF0891B2),
    onAccent: Color(0xFFFFFFFF),
    selected: Color(0xFFD6F0E3),
    heartRate: Color(0xFF7C3AED),
    spo2: Color(0xFF0E7490),
    activity: Color(0xFF047857),
    battery: Color(0xFFA16207),
    gyro: Color(0xFF7C3AED),
    axisX: Color(0xFF0891B2),
    axisY: Color(0xFF7C3AED),
    axisZ: Color(0xFFB45309),
    danger: Color(0xFFDC2626),
    warning: Color(0xFFB45309),
    success: Color(0xFF047857),
    info: Color(0xFF2563EB),
    unknown: Color(0xFF64748B),
    onSeverity: Color(0xFFFFFFFF),
    emergencyFill: Color(0xFFDC2626),
    emergencyPressed: Color(0xFFB91C1C),
    onEmergency: Color(0xFFFFFFFF),
    shadow: Color(0x1F14251E),
  );

  final Color background;
  /// Primary panels.
  final Color card;
  /// Secondary panels.
  final Color cardAlt;
  /// Notifications, dialogs, tooltips and snack bars.
  final Color floating;
  final Color border;
  final Color text;
  /// Secondary text.
  final Color muted;
  final Color accent;
  /// Secondary accent. Too light in Day mode for small text.
  final Color accentAlt;
  final Color onAccent;
  /// Fill of the selected tab, chip or segment.
  final Color selected;
  final Color heartRate;
  final Color spo2;
  final Color activity;
  final Color battery;
  final Color gyro;
  final Color axisX;
  final Color axisY;
  final Color axisZ;
  /// Severity: critical or emergency.
  final Color danger;
  /// Severity: warning or medium.
  final Color warning;
  /// Severity: normal or safe.
  final Color success;
  /// Severity: information.
  final Color info;
  /// Severity: unknown or unavailable.
  final Color unknown;
  /// Text on a solid severity colour.
  final Color onSeverity;
  /// Filled SOS button.
  final Color emergencyFill;
  final Color emergencyPressed;
  final Color onEmergency;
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
      floating: mix(floating, other.floating),
      border: mix(border, other.border),
      text: mix(text, other.text),
      muted: mix(muted, other.muted),
      accent: mix(accent, other.accent),
      accentAlt: mix(accentAlt, other.accentAlt),
      onAccent: mix(onAccent, other.onAccent),
      selected: mix(selected, other.selected),
      heartRate: mix(heartRate, other.heartRate),
      spo2: mix(spo2, other.spo2),
      activity: mix(activity, other.activity),
      battery: mix(battery, other.battery),
      gyro: mix(gyro, other.gyro),
      axisX: mix(axisX, other.axisX),
      axisY: mix(axisY, other.axisY),
      axisZ: mix(axisZ, other.axisZ),
      danger: mix(danger, other.danger),
      warning: mix(warning, other.warning),
      success: mix(success, other.success),
      info: mix(info, other.info),
      unknown: mix(unknown, other.unknown),
      onSeverity: mix(onSeverity, other.onSeverity),
      emergencyFill: mix(emergencyFill, other.emergencyFill),
      emergencyPressed: mix(emergencyPressed, other.emergencyPressed),
      onEmergency: mix(onEmergency, other.onEmergency),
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
    final scheme =
        ColorScheme.fromSeed(
          seedColor: palette.accent,
          brightness: brightness,
        ).copyWith(
          primary: palette.accent,
          onPrimary: palette.onAccent,
          secondary: palette.accentAlt,
          secondaryContainer: palette.selected,
          onSecondaryContainer: palette.text,
          surface: palette.card,
          onSurface: palette.text,
          onSurfaceVariant: palette.muted,
          surfaceContainerHigh: palette.floating,
          surfaceContainerHighest: palette.cardAlt,
          outline: palette.muted,
          outlineVariant: palette.border,
          error: palette.danger,
        );
    final control = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(kControlRadius),
    );
    final panel = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(kCardRadius),
      side: BorderSide(color: palette.border),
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
        indicatorColor: palette.selected,
        elevation: 0,
      ),
      dividerTheme: DividerThemeData(color: palette.border),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 48),
          shape: control,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 48),
          shape: control,
          side: BorderSide(color: palette.border),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(shape: control),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: palette.card,
        selectedColor: palette.selected,
        side: BorderSide(color: palette.border),
        shape: control,
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          backgroundColor: palette.card,
          selectedBackgroundColor: palette.selected,
          selectedForegroundColor: palette.text,
          side: BorderSide(color: palette.border),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: palette.floating,
        shape: panel,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: palette.floating,
        contentTextStyle: TextStyle(color: palette.text),
        shape: panel,
      ),
    );
  }
}
