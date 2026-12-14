import 'package:flutter_test/flutter_test.dart';
import 'package:vitasense/health/movement.dart';
import 'package:vitasense/health/status.dart';
import 'package:vitasense/models/telemetry.dart';

import 'support.dart';

void main() {
  test('no data is never reported as normal', () {
    final none = healthStatus(
      sosActive: false,
      sample: null,
      risk: RiskLevel.low,
    );
    expect(none.level, HealthLevel.unavailable);

    final unrated = healthStatus(
      sosActive: false,
      sample: sample(),
      risk: RiskLevel.unknown,
    );
    expect(unrated.level, HealthLevel.unavailable);
  });

  test('SOS, falls and the user limits raise the status', () {
    HealthStatus of({
      bool sos = false,
      bool? fall,
      RiskLevel risk = RiskLevel.low,
      int? high,
    }) => healthStatus(
      sosActive: sos,
      sample: sample(fallDetected: fall),
      risk: risk,
      heartRateHigh: high,
    );

    expect(of().level, HealthLevel.normal);
    expect(of(sos: true).level, HealthLevel.critical);
    expect(of(risk: RiskLevel.emergency).level, HealthLevel.critical);
    expect(of(fall: true).level, HealthLevel.warning);
    expect(of(high: 70).level, HealthLevel.warning);
  });

  test('"No Fall" needs a fall flag', () {
    expect(fallState(null), FallState.unavailable);
    expect(fallState(sample()), FallState.unavailable);
    expect(fallState(sample(fallDetected: false)), FallState.none);
    expect(fallState(sample(fallDetected: true)), FallState.detected);
    expect(
      fallState(sample(activity: 'Potential fall')),
      FallState.possible,
    );
  });

  test('a vital is stable only with enough recent readings', () {
    VitalLabel label(List<int> recent) =>
        vitalLabel(value: 78, recent: recent, spread: 10);
    expect(label([78]).text, 'Live');
    expect(label([76, 77, 78, 79, 80]).text, 'Stable');
    expect(label([60, 77, 78, 79, 95]).text, 'Changing');
    expect(
      vitalLabel(value: null, recent: const [], spread: 10).text,
      'No data',
    );
  });

  test('activity labels are grouped, unknown ones kept apart', () {
    expect(MovementType.of('Walking'), MovementType.walking);
    expect(MovementType.of('Potential fall'), MovementType.fall);
    expect(MovementType.of('Jogging'), MovementType.running);
    expect(MovementType.of('Cycling'), MovementType.other);
  });
}
