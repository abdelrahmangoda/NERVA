import 'dart:io';

import 'package:flutter/services.dart';
import 'package:vitasense/models/telemetry.dart';
import 'package:vitasense/profile/user_profile.dart';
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
  bool? fallDetected,
}) => Telemetry(
  timestamp: at ?? DateTime.now(),
  fallDetected: fallDetected,
  heartRate: heartRate,
  spo2: 98,
  battery: battery,
  motion: MotionSample(gyro: gyro),
  activity: activity,
  risk: risk,
);

/// Synthetic answers that fill every required question.
UserProfile completeProfile() => UserProfile(
  fullName: 'Test Person',
  birth: DateTime(1990, 6, 15),
  gender: Gender.undisclosed,
  heightCm: 175,
  weightKg: 70,
  smoking: Smoking.never,
  conditions: const {Condition.none},
  falls: Answer.no,
  fainting: Answer.undisclosed,
  takesMedication: Answer.no,
);

/// Loads the app font so layout tests measure real text. Call from setUpAll.
Future<void> loadAppFont() async {
  final loader = FontLoader('Figtree');
  for (final weight in const [400, 500, 600, 700, 800]) {
    loader.addFont(
      File(
        'assets/fonts/Figtree-$weight.ttf',
      ).readAsBytes().then((bytes) => ByteData.sublistView(bytes)),
    );
  }
  await loader.load();
}
