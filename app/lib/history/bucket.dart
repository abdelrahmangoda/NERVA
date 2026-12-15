/// Aggregated readings over a fixed interval.
library;

import 'dart:math' as math;

import '../models/telemetry.dart';

/// Numeric readings that are aggregated over time.
enum Metric {
  heartRate,
  spo2,
  temperature,
  humidity,
  battery,
  gyroX,
  gyroY,
  gyroZ,

  /// Rate of rotation regardless of direction, in degrees per second.
  motion,
  accelX,
  accelY,
  accelZ;

  num? of(Telemetry sample) => switch (this) {
    Metric.heartRate => sample.heartRate,
    Metric.spo2 => sample.spo2,
    Metric.temperature => sample.temperature,
    Metric.humidity => sample.humidity,
    Metric.battery => sample.battery,
    Metric.gyroX => sample.motion.gyro?.x,
    Metric.gyroY => sample.motion.gyro?.y,
    Metric.gyroZ => sample.motion.gyro?.z,
    Metric.motion => sample.motion.gyro?.magnitude,
    Metric.accelX => sample.motion.accel?.x,
    Metric.accelY => sample.motion.accel?.y,
    Metric.accelZ => sample.motion.accel?.z,
  };
}

enum Resolution {
  minute,
  hour,
  day;

  /// Start of the interval containing [time], in local time.
  DateTime floor(DateTime time) => switch (this) {
    Resolution.minute => DateTime.fromMillisecondsSinceEpoch(
      time.millisecondsSinceEpoch - time.millisecondsSinceEpoch % 60000,
    ),
    Resolution.hour => DateTime(time.year, time.month, time.day, time.hour),
    Resolution.day => DateTime(time.year, time.month, time.day),
  };
}

/// Summary of the readings that were present. Keeps the extremes and the mean
/// magnitude so that signed motion does not cancel itself out.
class Stat {
  int count = 0;
  double min = 0;
  double max = 0;
  double sum = 0;
  double sumAbs = 0;

  double get average => sum / count;
  double get meanAbs => sumAbs / count;
  double get peakAbs => math.max(min.abs(), max.abs());

  void add(num value) {
    final number = value.toDouble();
    min = count == 0 ? number : math.min(min, number);
    max = count == 0 ? number : math.max(max, number);
    sum += number;
    sumAbs += number.abs();
    count++;
  }

  void merge(Stat other) {
    if (other.count == 0) return;
    min = count == 0 ? other.min : math.min(min, other.min);
    max = count == 0 ? other.max : math.max(max, other.max);
    sum += other.sum;
    sumAbs += other.sumAbs;
    count += other.count;
  }

  List<num> toJson() => [count, min, max, sum, sumAbs];

  static Stat? fromJson(Object? json) {
    if (json is! List || json.length != 5) return null;
    if (json.any((value) => value is! num)) return null;
    final values = [for (final value in json) value as num];
    if (values[0] <= 0) return null;
    return Stat()
      ..count = values[0].toInt()
      ..min = values[1].toDouble()
      ..max = values[2].toDouble()
      ..sum = values[3].toDouble()
      ..sumAbs = values[4].toDouble();
  }
}

class Bucket {
  Bucket(this.start);

  factory Bucket.of(Telemetry sample) =>
      Bucket(sample.timestamp)..addSample(sample);

  final DateTime start;
  final Map<Metric, Stat> stats = {};

  /// Battery percentage points seen to drop during this interval.
  double batteryUsed = 0;

  Stat? operator [](Metric metric) => stats[metric];

  void addSample(Telemetry sample) {
    for (final metric in Metric.values) {
      final value = metric.of(sample);
      if (value != null) (stats[metric] ??= Stat()).add(value);
    }
  }

  void merge(Bucket other) {
    for (final entry in other.stats.entries) {
      (stats[entry.key] ??= Stat()).merge(entry.value);
    }
    batteryUsed += other.batteryUsed;
  }

  Map<String, Object?> toJson() => {
    't': start.millisecondsSinceEpoch,
    if (batteryUsed > 0) 'used': batteryUsed,
    for (final entry in stats.entries) entry.key.name: entry.value.toJson(),
  };

  static Bucket? fromJson(Object? json) {
    if (json is! Map) return null;
    final time = json['t'];
    if (time is! int) return null;
    final bucket = Bucket(DateTime.fromMillisecondsSinceEpoch(time));
    final used = json['used'];
    if (used is num) bucket.batteryUsed = used.toDouble();
    for (final metric in Metric.values) {
      final stat = Stat.fromJson(json[metric.name]);
      if (stat != null) bucket.stats[metric] = stat;
    }
    return bucket;
  }
}
