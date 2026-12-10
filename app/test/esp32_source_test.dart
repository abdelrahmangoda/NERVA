import 'package:flutter_test/flutter_test.dart';
import '../lib/esp32_source.dart';

void main() {
  test('local endpoint validation and default path', () {
    expect(parseLocalEndpoint('192.168.4.1').toString(), 'http://192.168.4.1/telemetry');
    expect(() => parseLocalEndpoint('http://example.com/telemetry'), throwsFormatException);
  });
  test('partial sensor payload does not fabricate readings or prediction', () {
    final frame = parseTelemetry(<String, dynamic>{'mode': 'LAND', 'heartRate': 78});
    expect(frame.input.heartRate, 78);
    expect(frame.has('heartRate'), isTrue);
    expect(frame.has('spo2'), isFalse);
    expect(frame.has('gyro'), isFalse);
    expect(frame.battery, isNull);
    expect(frame.prediction.risk, 'UNKNOWN');
  });
  test('complete telemetry passes through the firmware risk', () {
    final frame = parseTelemetry(<String, dynamic>{'mode': 'AQUATIC', 'heartRate': 118,
      'spo2': 96, 'gyroX': 1.2, 'gyroY': -0.8, 'gyroZ': 2.4, 'depth': 1.4,
      'submersion': 18, 'battery': 80, 'riskLevel': 'WARNING', 'activity': 'Swimming'});
    expect(frame.input.aquatic, isTrue);
    expect(frame.has('gyro'), isTrue);
    expect(frame.prediction.risk, 'WARNING');
    expect(frame.battery, 80);
  });
  test('invalid samples rejected', () {
    expect(() => parseTelemetry(<String, dynamic>{'mode': 'LAND'}), throwsFormatException);
    expect(() => parseTelemetry(<String, dynamic>{'mode': 'LAND', 'spo2': 123}), throwsFormatException);
    expect(() => parseTelemetry(<String, dynamic>{'mode': 'OTHER', 'heartRate': 78}), throwsFormatException);
  });
}
