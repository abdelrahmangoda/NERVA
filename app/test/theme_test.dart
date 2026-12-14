import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vitasense/theme/alert_colors.dart';
import 'package:vitasense/theme/app_theme.dart';

double _contrast(Color a, Color b) {
  final x = a.computeLuminance();
  final y = b.computeLuminance();
  return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05);
}

void main() {
  test('severity and SOS colours match the design', () {
    expect(AppPalette.night.danger, const Color(0xFFFF5252));
    expect(AppPalette.night.warning, const Color(0xFFFBBF24));
    expect(AppPalette.night.info, const Color(0xFF60A5FA));
    expect(AppPalette.day.danger, const Color(0xFFDC2626));
    expect(AppPalette.day.warning, const Color(0xFFB45309));
    expect(AppPalette.day.info, const Color(0xFF2563EB));
    expect(AppPalette.night.background, const Color(0xFF000000));
    expect(AppPalette.night.emergencyFill, const Color(0xFFDC2626));
    expect(AppPalette.night.emergencyPressed, const Color(0xFFB91C1C));
    expect(AppPalette.night.onEmergency, const Color(0xFFFFFFFF));
    expect(AppPalette.day.emergencyFill, const Color(0xFFB91C2C));
    expect(AppPalette.day.emergencyPressed, const Color(0xFF991B1B));
    expect(AppPalette.day.onEmergency, const Color(0xFFFFF0DC));
    for (final palette in [AppPalette.night, AppPalette.day]) {
      for (final fill in [palette.emergencyFill, palette.emergencyPressed]) {
        expect(
          _contrast(palette.onEmergency, fill),
          greaterThanOrEqualTo(4.5),
        );
      }
      expect(palette.emergencyFill, isNot(palette.accent));
    }
  });

  test('day mode uses the two brand colours', () {
    expect(AppPalette.day.background, const Color(0xFFFFF0DC));
    expect(AppPalette.day.accent, const Color(0xFF790B13));
    expect(AppPalette.night.accent, const Color(0xFF6EE7B7));
    // Brand colour is never an emergency indicator.
    expect(AppPalette.day.danger, isNot(AppPalette.day.accent));
  });

  test('text is readable on cards and notifications', () {
    for (final palette in [AppPalette.night, AppPalette.day]) {
      for (final surface in [palette.card, palette.floating]) {
        for (final color in [palette.text, palette.muted, palette.accent]) {
          expect(_contrast(color, surface), greaterThanOrEqualTo(4.5));
        }
      }
      for (final color in [
        palette.danger,
        palette.warning,
        palette.success,
        palette.info,
        palette.unknown,
      ]) {
        // Alerts carry their text on the floating surface.
        expect(_contrast(color, palette.floating), greaterThanOrEqualTo(4.5));
        // On the warmer day card these are icons and bold labels.
        expect(_contrast(color, palette.card), greaterThanOrEqualTo(3.9));
        expect(
          _contrast(palette.onSeverity, color),
          greaterThanOrEqualTo(4.5),
        );
      }
      expect(
        _contrast(palette.onHero, palette.hero),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrast(palette.onNav, palette.nav),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrast(palette.onNavSelected, palette.navSelected),
        greaterThanOrEqualTo(4.5),
      );
    }
  });

  test('notification colours are readable in both themes', () {
    for (final colors in [AlertColors.day, AlertColors.night]) {
      for (final color in [
        colors.text,
        colors.muted,
        colors.critical,
        colors.warning,
        colors.brand,
      ]) {
        expect(_contrast(color, colors.surface), greaterThanOrEqualTo(4.5));
      }
      for (final fill in [colors.critical, colors.warning]) {
        expect(
          _contrast(colors.onSeverity, fill),
          greaterThanOrEqualTo(4.5),
        );
      }
      expect(
        _contrast(colors.onBrand, colors.brand),
        greaterThanOrEqualTo(4.5),
      );
    }
  });
}
