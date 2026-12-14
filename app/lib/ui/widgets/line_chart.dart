import 'dart:math' as math;

/// Smallest 1, 2, 2.5, 5 or 10 multiple of a power of ten that covers [value].
double niceCeil(double value) {
  if (value <= 0) return 1;
  final magnitude = math
      .pow(10, (math.log(value) / math.ln10).floor())
      .toDouble();
  for (final step in const [1.0, 2.0, 2.5, 5.0, 10.0]) {
    if (value <= step * magnitude) return step * magnitude;
  }
  return 10 * magnitude;
}
