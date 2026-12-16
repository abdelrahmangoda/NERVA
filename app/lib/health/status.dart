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
  final (vRisk, vReason) = vitalRisk(sample);
  if (vRisk == RiskLevel.emergency) {
    return HealthStatus(
      HealthLevel.critical,
      '${vReason ?? 'Critical vital reading'} • Auto-emergency active.',
    );
  }
  if (sample.fallDetected == true) {
    return HealthStatus(HealthLevel.warning, '$source reports a fall.');
  }
  if (risk == RiskLevel.warning) {
    return HealthStatus(HealthLevel.warning, '$source reports a warning.');
  }
  if (vRisk == RiskLevel.warning) {
    return HealthStatus(
      HealthLevel.warning,
      vReason ?? 'Vital reading outside normal range.',
    );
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

enum VitalSeverity { none, normal, warning, critical }

/// Evaluates heart rate and SpO2 against safety ranges.
(RiskLevel, String?) vitalRisk(Telemetry sample) {
  final hr = sample.heartRate;
  final spo2 = sample.spo2;
  if (hr != null && (hr < 40 || hr > 170)) {
    return (RiskLevel.emergency, 'Critical heart rate ($hr BPM)');
  }
  if (spo2 != null && spo2 < 90) {
    return (RiskLevel.emergency, 'Critical SpO₂ ($spo2%)');
  }
  if (hr != null && (hr < 50 || hr > 140)) {
    return (
      RiskLevel.warning,
      hr > 140 ? 'High heart rate ($hr BPM)' : 'Low heart rate ($hr BPM)',
    );
  }
  if (spo2 != null && spo2 < 95) {
    return (RiskLevel.warning, 'Low SpO₂ ($spo2%)');
  }
  final temp = sample.temperature;
  if (temp != null && (temp < 5 || temp > 40)) {
    return (
      RiskLevel.emergency,
      'Extreme temperature (${temp.toStringAsFixed(1)} °C)',
    );
  }
  if (temp != null && (temp < 15 || temp > 32)) {
    return (
      RiskLevel.warning,
      temp > 32
          ? 'High temperature (${temp.toStringAsFixed(1)} °C)'
          : 'Low temperature (${temp.toStringAsFixed(1)} °C)',
    );
  }
  final hum = sample.humidity;
  if (hum != null && (hum < 20 || hum > 85)) {
    return (
      RiskLevel.emergency,
      'Extreme humidity (${hum.toStringAsFixed(1)}%)',
    );
  }
  if (hum != null && (hum < 30 || hum > 70)) {
    return (
      RiskLevel.warning,
      hum > 70
          ? 'High humidity (${hum.toStringAsFixed(1)}%)'
          : 'Low humidity (${hum.toStringAsFixed(1)}%)',
    );
  }
  return (RiskLevel.low, null);
}

VitalLabel temperatureLabel(double? value) {
  if (value == null) return const VitalLabel('No data');
  if (value < 5 || value > 40) {
    return const VitalLabel(
      'Critical',
      alert: true,
      severity: VitalSeverity.critical,
    );
  }
  if (value < 15) {
    return const VitalLabel(
      'Cold',
      alert: true,
      severity: VitalSeverity.warning,
    );
  }
  if (value > 32) {
    return const VitalLabel(
      'Warm',
      alert: true,
      severity: VitalSeverity.warning,
    );
  }
  return const VitalLabel('Normal', severity: VitalSeverity.normal);
}

VitalLabel humidityLabel(double? value) {
  if (value == null) return const VitalLabel('No data');
  if (value < 20 || value > 85) {
    return const VitalLabel(
      'Critical',
      alert: true,
      severity: VitalSeverity.critical,
    );
  }
  if (value < 30) {
    return const VitalLabel(
      'Dry',
      alert: true,
      severity: VitalSeverity.warning,
    );
  }
  if (value > 70) {
    return const VitalLabel(
      'Humid',
      alert: true,
      severity: VitalSeverity.warning,
    );
  }
  return const VitalLabel('Normal', severity: VitalSeverity.normal);
}

/// The short label under a heart-rate or SpO₂ value.
class VitalLabel {
  const VitalLabel(
    this.text, {
    this.alert = false,
    this.severity = VitalSeverity.none,
  });

  final String text;
  final bool alert;
  final VitalSeverity severity;
}

/// [recent] holds the readings of the last minute. "Stable" only says that they
/// varied by no more than [spread]; it is not a medical judgement.
VitalLabel vitalLabel({
  required int? value,
  required Iterable<int> recent,
  required int spread,
  int? low,
  int? high,
  bool isSpo2 = false,
  bool readingInProgress = false,
}) {
  if (value == null) {
    return VitalLabel(
      readingInProgress ? 'Reading...' : 'No data',
      severity: readingInProgress ? VitalSeverity.normal : VitalSeverity.none,
    );
  }

  final VitalSeverity rangeSeverity;
  final String? rangeText;
  if (isSpo2) {
    if (value < 90) {
      rangeSeverity = VitalSeverity.critical;
      rangeText = 'Critical';
    } else if (value < 95) {
      rangeSeverity = VitalSeverity.warning;
      rangeText = 'Low';
    } else {
      rangeSeverity = VitalSeverity.normal;
      rangeText = null;
    }
  } else {
    if (value < 40 || value > 170) {
      rangeSeverity = VitalSeverity.critical;
      rangeText = 'Critical';
    } else if (value < 50) {
      rangeSeverity = VitalSeverity.warning;
      rangeText = 'Low';
    } else if (value > 140) {
      rangeSeverity = VitalSeverity.warning;
      rangeText = 'High';
    } else {
      rangeSeverity = VitalSeverity.normal;
      rangeText = null;
    }
  }

  switch (limitState(value, low, high)) {
    case LimitState.above:
      return VitalLabel(
        rangeSeverity == VitalSeverity.critical ? 'Critical' : 'Above limit',
        alert: true,
        severity: rangeSeverity == VitalSeverity.critical
            ? VitalSeverity.critical
            : VitalSeverity.warning,
      );
    case LimitState.below:
      return VitalLabel(
        rangeSeverity == VitalSeverity.critical ? 'Critical' : 'Below limit',
        alert: true,
        severity: rangeSeverity == VitalSeverity.critical
            ? VitalSeverity.critical
            : VitalSeverity.warning,
      );
    case LimitState.within:
      return VitalLabel(
        rangeText ?? 'Within limit',
        alert: rangeSeverity != VitalSeverity.normal,
        severity: rangeSeverity,
      );
    case LimitState.notSet:
      if (rangeText != null) {
        return VitalLabel(
          rangeText,
          alert: true,
          severity: rangeSeverity,
        );
      }
      if (recent.length < 5) {
        return const VitalLabel('Live', severity: VitalSeverity.normal);
      }
      var lowest = recent.first;
      var highest = recent.first;
      for (final reading in recent) {
        if (reading < lowest) lowest = reading;
        if (reading > highest) highest = reading;
      }
      return VitalLabel(
        highest - lowest <= spread ? 'Stable' : 'Changing',
        severity: VitalSeverity.normal,
      );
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
