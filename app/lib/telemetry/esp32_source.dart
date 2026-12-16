import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/telemetry.dart';
import 'telemetry_source.dart';

/// Accepts only HTTP(S) URLs on localhost or a private IPv4 network.
Uri parseLocalEndpoint(String text) {
  final raw = text.trim();
  final uri = Uri.parse(raw.contains('://') ? raw : 'http://$raw');
  final octets = uri.host.split('.').map(int.tryParse).toList();
  final ipv4 =
      octets.length == 4 &&
      octets.every((part) => part != null && part >= 0 && part <= 255);
  final private =
      ipv4 &&
      (octets[0] == 10 ||
          octets[0] == 127 ||
          (octets[0] == 192 && octets[1] == 168) ||
          (octets[0] == 172 && octets[1]! >= 16 && octets[1]! <= 31));
  if (!['http', 'https'].contains(uri.scheme) ||
      (!private && uri.host != 'localhost') ||
      uri.userInfo.isNotEmpty ||
      uri.hasFragment ||
      uri.hasQuery) {
    throw const FormatException('Only local HTTP(S) telemetry URLs are supported');
  }
  return uri.path.isEmpty || uri.path == '/'
      ? uri.replace(path: '/telemetry')
      : uri;
}

/// Reads `GET /telemetry` from the wearable.
class Esp32TelemetrySource implements TelemetrySource {
  Esp32TelemetrySource(
    this.endpoint, {
    http.Client Function()? clientFactory,
    this.timeout = const Duration(seconds: 4),
  }) : _clientFactory = clientFactory ?? http.Client.new {
    _client = _clientFactory();
  }

  final Uri endpoint;
  final Duration timeout;
  final http.Client Function() _clientFactory;
  late http.Client _client;
  bool _closed = false;

  @override
  Future<Telemetry> read() async {
    final client = _client;
    final request = http.Request('GET', endpoint)..followRedirects = false;
    try {
      final response = await client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(timeout);
      if (response.statusCode != 200) {
        throw FormatException('HTTP ${response.statusCode}');
      }
      final Object? payload;
      try {
        payload = jsonDecode(utf8.decode(response.bodyBytes));
      } on FormatException {
        throw const FormatException('Response is not valid JSON');
      }
      return parseTelemetry(payload);
    } on TimeoutException {
      // Drop the stalled socket so abandoned requests cannot pile up.
      client.close();
      if (!_closed) _client = _clientFactory();
      rethrow;
    }
  }

  @override
  void close() {
    _closed = true;
    _client.close();
  }
}

/// Validates one payload of the contract in docs/ESP32_INTEGRATION.md.
Telemetry parseTelemetry(Object? payload, {DateTime? receivedAt}) {
  if (payload is! Map<String, dynamic>) {
    throw const FormatException('Expected a JSON object');
  }
  // Fields this app no longer uses, such as `mode`, are ignored so that
  // existing firmware keeps working.
  var readings = 0;
  double? reading(
    String key,
    double min,
    double max, {
    bool allowPlaceholder = false,
  }) {
    final value = payload[key];
    if (value == null) return null;
    // The TinyML sketch in ai/iot prints -1 for sensors that are not wired.
    if (allowPlaceholder && value == -1) return null;
    if (value is! num || !value.isFinite || value < min || value > max) {
      throw FormatException('Invalid $key');
    }
    readings++;
    return value.toDouble();
  }

  final heartRate = reading('heartRate', 0, 300, allowPlaceholder: true);
  final spo2 = reading('spo2', 0, 100, allowPlaceholder: true);
  final temperature = reading('temperature', -40, 85, allowPlaceholder: true);
  final humidity = reading('humidity', 0, 100, allowPlaceholder: true);
  final battery = reading('battery', 0, 100, allowPlaceholder: true);
  final gx = reading('gyroX', -4000, 4000);
  final gy = reading('gyroY', -4000, 4000);
  final gz = reading('gyroZ', -4000, 4000);
  final ax = reading('accelX', -200, 200);
  final ay = reading('accelY', -200, 200);
  final az = reading('accelZ', -200, 200);

  final risk = RiskLevel.fromWire(payload['riskLevel']);
  final activity = _activityLabel(payload['activity']);
  final rawFall = payload['fallDetected'];
  final fallDetected = rawFall is bool ? rawFall : null;
  final rawReading = payload['vitalsReading'];
  final vitalsReading = rawReading is bool ? rawReading : false;
  if (readings == 0 &&
      risk == RiskLevel.unknown &&
      activity == null &&
      fallDetected == null &&
      !vitalsReading) {
    throw const FormatException('No telemetry fields present');
  }

  // Optional additive fields. A bad value is ignored, not fatal.
  final rawConfidence = payload['modelConfidence'];
  final confidence =
      rawConfidence is num && rawConfidence >= 0 && rawConfidence <= 1
      ? rawConfidence.toDouble()
      : null;
  final rawDevice = payload['deviceId'];
  final deviceId =
      rawDevice is String && rawDevice.isNotEmpty && rawDevice.length <= 40
      ? rawDevice
      : null;

  final rawMode = payload['mode'];
  final aquatic = rawMode is String &&
      ['AQUATIC', 'AQUA'].contains(rawMode.toUpperCase());

  return Telemetry(
    timestamp: receivedAt ?? DateTime.now(),
    heartRate: heartRate?.round(),
    spo2: spo2?.round(),
    temperature: temperature,
    humidity: humidity,
    battery: battery?.round(),
    fallDetected: fallDetected,
    aquatic: aquatic,
    vitalsReading: vitalsReading,
    motion: MotionSample(
      gyro: gx != null && gy != null && gz != null ? Axes(gx, gy, gz) : null,
      accel: ax != null && ay != null && az != null ? Axes(ax, ay, az) : null,
    ),
    activity: activity,
    risk: risk,
    modelConfidence: confidence,
    deviceId: deviceId,
  );
}

String? _activityLabel(Object? raw) {
  if (raw is! String) return null;
  final text = raw.trim();
  if (text.isEmpty || text.length > 80 || text.toUpperCase() == 'UNKNOWN') {
    return null;
  }
  // Model class names arrive in capitals, e.g. WALKING.
  if (text != text.toUpperCase()) return text;
  final words = text.replaceAll('_', ' ').toLowerCase();
  return words.substring(0, 1).toUpperCase() + words.substring(1);
}
