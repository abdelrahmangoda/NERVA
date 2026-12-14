import 'package:flutter/material.dart';

import '../../profile/user_profile.dart';
import '../../theme/app_theme.dart';
import '../format.dart';

const double _low = 14;
const double _high = 40;

/// BMI value, adult category and where it sits on the scale.
class BmiSummary extends StatelessWidget {
  const BmiSummary({
    super.key,
    required this.bmi,
    required this.age,
    this.updated,
  });

  final double? bmi;
  final int? age;

  /// When the saved height or weight last changed.
  final DateTime? updated;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final value = bmi;
    final category = bmiClass(value, age);
    final muted = TextStyle(color: palette.muted, fontSize: 12);
    final note = value == null
        ? 'Enter height and weight to calculate BMI.'
        : category != null
        ? category.label
        : age == null
        ? 'Add your date of birth to see a category.'
        : 'Adult categories apply from age $kAdultAge.';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          value == null ? 'BMI —' : 'BMI ${value.toStringAsFixed(1)}',
          key: const Key('profile-bmi'),
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
        ),
        Text(
          note,
          key: const Key('profile-bmi-class'),
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        if (category != null) ...[
          const SizedBox(height: 8),
          Semantics(
            label: 'BMI scale: ${category.label}',
            child: SizedBox(
              height: 18,
              child: CustomPaint(
                painter: _ScalePainter(
                  value!,
                  [
                    (kHealthyBmi, palette.info),
                    (kOverweightBmi, palette.success),
                    (kObesityBmi, palette.warning),
                    (_high, palette.danger),
                  ],
                  palette.text,
                ),
              ),
            ),
          ),
        ],
        const SizedBox(height: 4),
        if (updated != null)
          Text('Last updated ${dateLabel(updated!)}', style: muted),
        Text('BMI is a screening measure, not a diagnosis.', style: muted),
      ],
    );
  }
}

class _ScalePainter extends CustomPainter {
  const _ScalePainter(this.value, this.bands, this.marker);

  final double value;

  /// (upper bound, colour), lowest first.
  final List<(double, Color)> bands;
  final Color marker;

  @override
  void paint(Canvas canvas, Size size) {
    double x(double bmi) =>
        ((bmi - _low) / (_high - _low)).clamp(0.0, 1.0) * size.width;
    var from = _low;
    for (final (to, color) in bands) {
      canvas.drawRect(
        Rect.fromLTRB(x(from), 6, x(to) - 1.5, 13),
        Paint()..color = color,
      );
      from = to;
    }
    final at = x(value).clamp(2.0, size.width - 2);
    canvas.drawRRect(
      RRect.fromLTRBR(at - 2, 0, at + 2, size.height, const Radius.circular(2)),
      Paint()..color = marker,
    );
  }

  @override
  bool shouldRepaint(_ScalePainter old) => old.value != value;
}
