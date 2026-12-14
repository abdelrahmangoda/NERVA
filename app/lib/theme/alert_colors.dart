import 'package:flutter/material.dart';

/// Colours of the floating notification and its confirmation dialog. The base
/// Day and Night palettes are unchanged.
class AlertColors {
  const AlertColors({
    required this.surface,
    required this.secondary,
    required this.text,
    required this.muted,
    required this.border,
    required this.critical,
    required this.warning,
    required this.onSeverity,
    required this.brand,
    required this.onBrand,
    required this.shadow,
  });

  static const day = AlertColors(
    surface: Color(0xFFFFF7EB),
    secondary: Color(0xFFFFF0DC),
    text: Color(0xFF790B13),
    muted: Color(0xFF80645C),
    border: Color(0xFFE8D4C3),
    critical: Color(0xFFDC2626),
    warning: Color(0xFFB45309),
    onSeverity: Color(0xFFFFFFFF),
    brand: Color(0xFF790B13),
    onBrand: Color(0xFFFFF0DC),
    shadow: Color(0x2E4A0A0F),
  );

  static const night = AlertColors(
    surface: Color(0xFF161619),
    secondary: Color(0xFF222226),
    text: Color(0xFFF5F5F5),
    muted: Color(0xFFA1A1AA),
    border: Color(0xFF303034),
    critical: Color(0xFFFF5252),
    warning: Color(0xFFFBBF24),
    onSeverity: Color(0xFF141416),
    brand: Color(0xFF6EE7B7),
    onBrand: Color(0xFF04231A),
    shadow: Color(0xB3000000),
  );

  static AlertColors of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? night : day;

  final Color surface;

  /// Fill of the secondary button.
  final Color secondary;
  final Color text;
  final Color muted;
  final Color border;
  final Color critical;
  final Color warning;
  final Color onSeverity;
  final Color brand;
  final Color onBrand;
  final Color shadow;
}
