import 'dart:math' as math;

import '../models/telemetry.dart';
import 'telemetry_source.dart';

/// Scripted test data, only used while Simulation is enabled in Settings.
/// It is not a model and contains no medical thresholds.
class SimulationSource implements TelemetrySource {
  SimulationSource({this.aquatic = false});

  bool aquatic;
  int _tick = 0;

  @override
  Future<Telemetry> read() async {
    final tick = _tick++;
    // Every 30 samples, samples 20 to 24 report a scripted risk event.
    final step = tick % 30;
    final event = step >= 20 && step < 25;
    final swing = event ? 120.0 : (aquatic ? 30.0 : 4.0);
    final wave = math.sin(tick / 3);
    return Telemetry(
      timestamp: DateTime.now(),
      aquatic: aquatic,
      origin: TelemetryOrigin.simulation,
      heartRate: (aquatic ? 118 : 78) + (event ? 24 : 0) + tick % 5 - 2,
      spo2: (aquatic ? 96 : 98) - (event ? 5 : 0) - tick % 2,
      battery: 82,
      depth: aquatic ? (event ? 1.8 : 1.4) : 0.0,
      submersion: aquatic ? (event ? 52 : (tick % 20)) : 0,
      motion: MotionSample(
        gyro: Axes(
          swing * wave,
          -swing * 0.6 * math.cos(tick / 4),
          swing * 0.4 * math.sin(tick / 2 + 1),
        ),
        accel: Axes(0.3 * wave, -0.2 * wave, 9.8),
      ),
      activity: event
          ? (aquatic ? 'Aquatic distress risk' : 'Potential fall')
          : (aquatic ? 'Swimming' : 'Walking'),
      risk: event
          ? (aquatic ? RiskLevel.emergency : RiskLevel.warning)
          : RiskLevel.low,
    );
  }

  @override
  void close() {}
}
