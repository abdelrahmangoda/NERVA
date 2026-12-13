import '../models/telemetry.dart';

/// One pull-based telemetry provider. A future BLE or cloud adapter only has
/// to implement this.
abstract class TelemetrySource {
  /// Returns one sample, or throws if no valid sample is available.
  Future<Telemetry> read();

  void close();
}
