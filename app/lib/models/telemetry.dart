/// Sensor data models shared by telemetry, AI, storage and UI.
///
/// A `null` value always means "not reported". Never substitute a default.
library;

/// One three-axis reading.
class Axes {
  const Axes(this.x, this.y, this.z);

  final double x;
  final double y;
  final double z;

  List<double> toJson() => [x, y, z];

  static Axes? fromJson(Object? json) {
    if (json is! List || json.length != 3) return null;
    final x = json[0];
    final y = json[1];
    final z = json[2];
    if (x is! num || y is! num || z is! num) return null;
    return Axes(x.toDouble(), y.toDouble(), z.toDouble());
  }
}

/// Motion data kept for the UI (gyroscope) and future ML (accelerometer).
class MotionSample {
  const MotionSample({this.gyro, this.accel});

  /// Angular velocity in degrees per second.
  final Axes? gyro;

  /// Acceleration in m/s². Stored for model integration, not shown in the UI.
  final Axes? accel;
}

enum RiskLevel {
  unknown('UNKNOWN'),
  low('LOW'),
  warning('WARNING'),
  emergency('EMERGENCY');

  const RiskLevel(this.wire);

  /// The value used by the telemetry contract.
  final String wire;

  bool get isAbnormal =>
      this == RiskLevel.warning || this == RiskLevel.emergency;

  static RiskLevel fromWire(Object? value) => RiskLevel.values.firstWhere(
    (level) => level.wire == value,
    orElse: () => RiskLevel.unknown,
  );
}

enum TelemetryOrigin { device, simulation }

/// One sample as received from a telemetry source.
class Telemetry {
  const Telemetry({
    required this.timestamp,
    required this.aquatic,
    this.origin = TelemetryOrigin.device,
    this.heartRate,
    this.spo2,
    this.battery,
    this.depth,
    this.submersion,
    this.motion = const MotionSample(),
    this.activity,
    this.risk = RiskLevel.unknown,
    this.modelConfidence,
    this.deviceId,
  });

  /// Time the app received the sample.
  final DateTime timestamp;
  final bool aquatic;
  final TelemetryOrigin origin;
  final int? heartRate;
  final int? spo2;
  final int? battery;
  final double? depth;
  final int? submersion;
  final MotionSample motion;

  /// Prediction fields, exactly as reported by the source.
  final String? activity;
  final RiskLevel risk;
  final double? modelConfidence;
  final String? deviceId;

  bool get simulated => origin == TelemetryOrigin.simulation;

  Map<String, dynamic> toJson() => {
    't': timestamp.millisecondsSinceEpoch,
    'aq': aquatic,
    'hr': ?heartRate,
    'spo2': ?spo2,
    'bat': ?battery,
    'depth': ?depth,
    'sub': ?submersion,
    'gyro': ?motion.gyro?.toJson(),
    'accel': ?motion.accel?.toJson(),
    'act': ?activity,
    if (risk != RiskLevel.unknown) 'risk': risk.wire,
    'conf': ?modelConfidence,
    'dev': ?deviceId,
  };

  /// Restores a stored device sample. Returns null for malformed records.
  static Telemetry? fromJson(Object? json) {
    if (json is! Map) return null;
    final Map<Object?, Object?> map = json;
    final time = map['t'];
    final aquatic = map['aq'];
    if (time is! int || aquatic is! bool) return null;
    T? read<T>(String key) {
      final value = map[key];
      return value is T ? value : null;
    }

    return Telemetry(
      timestamp: DateTime.fromMillisecondsSinceEpoch(time),
      aquatic: aquatic,
      heartRate: read<num>('hr')?.round(),
      spo2: read<num>('spo2')?.round(),
      battery: read<num>('bat')?.round(),
      depth: read<num>('depth')?.toDouble(),
      submersion: read<num>('sub')?.round(),
      motion: MotionSample(
        gyro: Axes.fromJson(map['gyro']),
        accel: Axes.fromJson(map['accel']),
      ),
      activity: read<String>('act'),
      risk: RiskLevel.fromWire(map['risk']),
      modelConfidence: read<num>('conf')?.toDouble(),
      deviceId: read<String>('dev'),
    );
  }
}
