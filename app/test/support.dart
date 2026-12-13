import 'package:vitasense/models/telemetry.dart';
import 'package:vitasense/telemetry/telemetry_source.dart';

/// Returns each result in turn, then keeps repeating the last one.
class FakeSource implements TelemetrySource {
  FakeSource(this.results);

  final List<Object> results;
  int reads = 0;
  bool closed = false;

  @override
  Future<Telemetry> read() async {
    final index = reads < results.length ? reads : results.length - 1;
    reads++;
    final result = results[index];
    if (result is Telemetry) return result;
    throw result;
  }

  @override
  void close() => closed = true;
}

Telemetry sample({
  DateTime? at,
  RiskLevel risk = RiskLevel.low,
  String? activity = 'Walking',
  int? heartRate = 78,
  Axes? gyro = const Axes(1.5, -2.5, 3.5),
  int? battery = 82,
}) => Telemetry(
  timestamp: at ?? DateTime.now(),
  aquatic: false,
  heartRate: heartRate,
  spo2: 98,
  battery: battery,
  motion: MotionSample(gyro: gyro),
  activity: activity,
  risk: risk,
);
