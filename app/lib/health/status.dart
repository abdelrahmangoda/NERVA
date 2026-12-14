/// What the dashboard says about the latest data. The app has no medical
/// thresholds: it reports the wearable's own risk level and the limits the
/// user set.
library;

import '../models/telemetry.dart';

enum HealthLevel {
  normal('Normal'),
  warning('Warning'),
  critical('Critical'),
  unavailable('Unavailable');

  const HealthLevel(this.title);
  final String title;
}

class HealthStatus {
  const HealthStatus(this.level, this.description);

  final HealthLevel level;
  final String description;
}

HealthStatus healthStatus({
  required bool sosActive,
  required Telemetry? sample,
  required RiskLevel risk,
  int? heartRateLow,
  int? heartRateHigh,
  int? spo2Low,
}) {
  if (sosActive) {
    return const HealthStatus(
      HealthLevel.critical,
      'Manual SOS recorded. See History for delivery.',
    );
  }
  if (sample == null) {
    return const HealthStatus(HealthLevel.unavailable, 'No live readings.');
  }
  final source = sample.simulated ? 'Simulation' : 'Device';
  if (risk == RiskLevel.emergency) {
    return HealthStatus(HealthLevel.critical, '$source reports an emergency.');
  }
  if (sample.fallDetected == true) {
    return HealthStatus(HealthLevel.warning, '$source reports a fall.');
  }
  if (risk == RiskLevel.warning) {
    return HealthStatus(HealthLevel.warning, '$source reports a warning.');
  }

  final heart = limitState(sample.heartRate, heartRateLow, heartRateHigh);
  if (heart == LimitState.above || heart == LimitState.below) {
    return HealthStatus(
      HealthLevel.warning,
      'Heart rate is ${heart.name} your limit.',
    );
  }
  if (limitState(sample.spo2, spo2Low, null) == LimitState.below) {
    return const HealthStatus(
      HealthLevel.warning,
      'SpO₂ is below your limit.',
    );
  }

  if (risk == RiskLevel.low) {
    return HealthStatus(HealthLevel.normal, '$source reports low risk.');
  }
  return const HealthStatus(
    HealthLevel.unavailable,
    'No risk level reported.',
  );
}

enum LimitState { notSet, within, above, below }

LimitState limitState(int? value, int? low, int? high) {
  if (value == null || (low == null && high == null)) return LimitState.notSet;
  if (low != null && value < low) return LimitState.below;
  if (high != null && value > high) return LimitState.above;
  return LimitState.within;
}

/// The short label under a heart-rate or SpO₂ value.
class VitalLabel {
  const VitalLabel(this.text, {this.alert = false});

  final String text;
  final bool alert;
}

/// [recent] holds the readings of the last minute. "Stable" only says that they
/// varied by no more than [spread]; it is not a medical judgement.
VitalLabel vitalLabel({
  required int? value,
  required Iterable<int> recent,
  required int spread,
  int? low,
  int? high,
}) {
  if (value == null) return const VitalLabel('No data');
  switch (limitState(value, low, high)) {
    case LimitState.above:
      return const VitalLabel('Above limit', alert: true);
    case LimitState.below:
      return const VitalLabel('Below limit', alert: true);
    case LimitState.within:
      return const VitalLabel('Within limit');
    case LimitState.notSet:
      if (recent.length < 5) return const VitalLabel('Live');
      var lowest = recent.first;
      var highest = recent.first;
      for (final reading in recent) {
        if (reading < lowest) lowest = reading;
        if (reading > highest) highest = reading;
      }
      return VitalLabel(highest - lowest <= spread ? 'Stable' : 'Changing');
  }
}

enum FallState {
  /// The wearable's fall flag is set.
  detected('Fall Detected'),

  /// An activity label names a fall, without a fall flag.
  possible('Possible Fall'),

  /// The wearable's fall flag says there is no fall.
  none('No Fall'),
  unavailable('Unavailable');

  const FallState(this.label);
  final String label;
}

FallState fallState(Telemetry? sample) {
  if (sample == null) return FallState.unavailable;
  if (sample.fallDetected == true) return FallState.detected;
  if (sample.activity?.toLowerCase().contains('fall') ?? false) {
    return FallState.possible;
  }
  return sample.fallDetected == false ? FallState.none : FallState.unavailable;
}
