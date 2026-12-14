import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:vitasense/models/telemetry.dart';
import 'package:vitasense/telemetry/esp32_source.dart';

void main() {
  test('local endpoint validation and default path', () {
    expect(
      parseLocalEndpoint('192.168.4.1').toString(),
      'http://192.168.4.1/telemetry',
    );
    expect(
      () => parseLocalEndpoint('http://example.com/telemetry'),
      throwsFormatException,
    );
  });

  test('partial payload does not fabricate readings or a prediction', () {
    final frame = parseTelemetry(<String, dynamic>{
      'mode': 'LAND',
      'heartRate': 78,
    });
    expect(frame.heartRate, 78);
    expect(frame.spo2, isNull);
    expect(frame.motion.gyro, isNull);
    expect(frame.battery, isNull);
    expect(frame.activity, isNull);
    expect(frame.risk, RiskLevel.unknown);
  });

  test('complete telemetry, including accelerometer, is kept', () {
    final frame = parseTelemetry(<String, dynamic>{
      'mode': 'AQUATIC',
      'fallDetected': true,
      'heartRate': 118,
      'spo2': 96,
      'gyroX': 1.2,
      'gyroY': -0.8,
      'gyroZ': 2.4,
      'accelX': 0.1,
      'accelY': 0.2,
      'accelZ': 9.8,
      'depth': 1.4,
      'submersion': 18,
      'battery': 80,
      'riskLevel': 'WARNING',
      'activity': 'Walking',
    });
    // Retired fields from older firmware are ignored, not rejected.
    expect(frame.fallDetected, isTrue);
    expect(frame.toJson().keys, isNot(contains('depth')));
    expect(frame.motion.gyro?.y, -0.8);
    expect(frame.motion.accel?.z, 9.8);
    expect(frame.risk, RiskLevel.warning);
    expect(frame.battery, 80);
    expect(frame.modelConfidence, isNull);
  });

  test('TinyML sketch output with -1 placeholders is accepted', () {
    final frame = parseTelemetry(<String, dynamic>{
      'deviceId': 'WG014',
      'mode': 'LAND',
      'activity': 'WALKING',
      'heartRate': -1,
      'spo2': -1,
      'depth': -1.0,
      'riskLevel': 'LOW',
      'modelConfidence': 0.93,
      'battery': -1,
    });
    expect(frame.heartRate, isNull);
    expect(frame.spo2, isNull);
    expect(frame.fallDetected, isNull);
    expect(frame.battery, isNull);
    expect(frame.activity, 'Walking');
    expect(frame.modelConfidence, 0.93);
    expect(frame.deviceId, 'WG014');
  });

  test('an incomplete gyroscope reading is not shown', () {
    final frame = parseTelemetry(<String, dynamic>{
      'mode': 'LAND',
      'gyroX': 4,
    });
    expect(frame.motion.gyro, isNull);
  });

  test('invalid samples are rejected', () {
    for (final payload in <Object?>[
      <String, dynamic>{'mode': 'LAND'},
      <String, dynamic>{'mode': 'LAND', 'spo2': 123},
      <String, dynamic>{'mode': 'LAND', 'heartRate': -2},
      <String, dynamic>{'mode': 'LAND', 'heartRate': '78'},
      [1, 2, 3],
    ]) {
      expect(() => parseTelemetry(payload), throwsFormatException);
    }
  });

  test('the mode field is optional and the fall flag is strict', () {
    expect(parseTelemetry(<String, dynamic>{'heartRate': 78}).heartRate, 78);
    expect(
      parseTelemetry(<String, dynamic>{'fallDetected': false}).fallDetected,
      isFalse,
    );
    expect(
      parseTelemetry(<String, dynamic>{
        'heartRate': 78,
        'fallDetected': 'yes',
      }).fallDetected,
      isNull,
    );
  });

  test('stored samples survive a round trip without inventing fields', () {
    final original = parseTelemetry(<String, dynamic>{
      'mode': 'LAND',
      'heartRate': 70,
      'gyroX': 1,
      'gyroY': 2,
      'gyroZ': 3,
    });
    final restored = Telemetry.fromJson(original.toJson())!;
    expect(restored.heartRate, 70);
    expect(restored.spo2, isNull);
    expect(restored.motion.gyro?.z, 3);
    expect(restored.motion.accel, isNull);
    expect(Telemetry.fromJson('bad'), isNull);
  });

  test('HTTP source reads one sample and rejects error responses', () async {
    var status = 200;
    final source = Esp32TelemetrySource(
      Uri.parse('http://192.168.4.1/telemetry'),
      clientFactory: () => MockClient(
        (request) async =>
            http.Response('{"mode":"LAND","heartRate":70}', status),
      ),
    );
    expect((await source.read()).heartRate, 70);
    status = 404;
    await expectLater(source.read(), throwsFormatException);
    source.close();
  });
}
