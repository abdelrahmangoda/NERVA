import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vitasense/theme/app_theme.dart';

double _contrast(Color a, Color b) {
  final x = a.computeLuminance();
  final y = b.computeLuminance();
  return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05);
}

void main() {
  test('severity and SOS colours match the design', () {
    expect(VitaPalette.night.danger, const Color(0xFFFF5252));
    expect(VitaPalette.night.warning, const Color(0xFFFBBF24));
    expect(VitaPalette.night.info, const Color(0xFF60A5FA));
    expect(VitaPalette.day.danger, const Color(0xFFDC2626));
    expect(VitaPalette.day.warning, const Color(0xFFB45309));
    expect(VitaPalette.day.info, const Color(0xFF2563EB));
    expect(VitaPalette.night.background, const Color(0xFF000000));
    for (final palette in [VitaPalette.night, VitaPalette.day]) {
      expect(palette.emergencyFill, const Color(0xFFDC2626));
      expect(palette.emergencyPressed, const Color(0xFFB91C1C));
    }
  });

  test('text is readable on cards and notifications', () {
    for (final palette in [VitaPalette.night, VitaPalette.day]) {
      for (final surface in [palette.card, palette.floating]) {
        for (final color in [
          palette.text,
          palette.muted,
          palette.accent,
          palette.danger,
          palette.warning,
          palette.success,
          palette.info,
          palette.unknown,
        ]) {
          expect(_contrast(color, surface), greaterThanOrEqualTo(4.5));
        }
      }
      for (final severity in [
        palette.danger,
        palette.warning,
        palette.success,
        palette.info,
        palette.unknown,
      ]) {
        expect(
          _contrast(palette.onSeverity, severity),
          greaterThanOrEqualTo(4.5),
        );
      }
    }
  });
}
