import 'dart:convert';
import 'package:http/http.dart' as http;
import 'ai_demo.dart';

// Local integration-test adapter. No cloud, diagnosis, or emergency delivery.
Uri parseLocalEndpoint(String text) {
  final raw = text.trim();
  final uri = Uri.parse(raw.contains('://') ? raw : 'http://$raw');
  final octets = uri.host.split('.').map(int.tryParse).toList();
  final ipv4 = octets.length == 4 && octets.every((x) => x != null && x >= 0 && x <= 255);
  final private = ipv4 && (octets[0] == 10 || octets[0] == 127 ||
      (octets[0] == 192 && octets[1] == 168) ||
      (octets[0] == 172 && octets[1]! >= 16 && octets[1]! <= 31));
  if (!['http', 'https'].contains(uri.scheme) || (!private && uri.host != 'localhost') ||
      uri.userInfo.isNotEmpty || uri.hasFragment || uri.hasQuery) {
    throw const FormatException('Only local HTTP(S) telemetry URLs are supported');
  }
  return uri.path.isEmpty || uri.path == '/' ? uri.replace(path: '/telemetry') : uri;
}

class Esp32MonitoringSource implements MonitoringSource {
  Esp32MonitoringSource(this.endpoint, {http.Client? client}) : _client = client ?? http.Client();
  final Uri endpoint;
  final http.Client _client;
  void close() => _client.close();
  @override
  Future<MonitorFrame> read({required bool aquatic, required int tick}) async {
    final request = http.Request('GET', endpoint)..followRedirects = false;
    final response = await _client.send(request).then(http.Response.fromStream)
        .timeout(const Duration(seconds: 4));
    if (response.statusCode != 200) throw FormatException('HTTP ${response.statusCode}');
    return parseTelemetry(jsonDecode(utf8.decode(response.bodyBytes)));
  }
}

MonitorFrame parseTelemetry(Object? payload) {
  if (payload is! Map<String, dynamic>) throw const FormatException('Expected a JSON object');
  final available = <String>{'mode'};
  final mode = payload['mode'];
  if (!['LAND', 'AQUATIC', 'AQUA'].contains(mode)) {
    throw const FormatException('mode must be LAND or AQUATIC');
  }
  double? reading(String key, double min, double max) {
    final n = payload[key];
    if (n == null) return null;
    if (n is! num || !n.isFinite || n < min || n > max) {
      throw FormatException('Invalid $key');
    }
    available.add(key);
    return n.toDouble();
  }
  final hr = reading('heartRate', 0, 300);
  final spo2 = reading('spo2', 0, 100);
  final battery = reading('battery', 0, 100);
  final depth = reading('depth', 0, 1000);
  final submersion = reading('submersion', 0, 86400);
  final gx = reading('gyroX', -4000, 4000);
  final gy = reading('gyroY', -4000, 4000);
  final gz = reading('gyroZ', -4000, 4000);
  if (gx != null && gy != null && gz != null) available.add('gyro');
  final ax = reading('accelX', -200, 200);
  final ay = reading('accelY', -200, 200);
  final az = reading('accelZ', -200, 200);
  final rawRisk = payload['riskLevel'];
  final risk = ['LOW', 'WARNING', 'EMERGENCY'].contains(rawRisk) ? rawRisk as String : 'UNKNOWN';
  final rawActivity = payload['activity'];
  final activity = rawActivity is String && rawActivity.trim().isNotEmpty && rawActivity.length <= 80 ? rawActivity.trim() : 'Unknown';
  if (available.length == 1 && risk == 'UNKNOWN' && activity == 'Unknown') {
    throw const FormatException('No telemetry fields present');
  }
  // Missing values use internal numeric sentinels only; the availability mask
  // prevents them from appearing as measurements or chart samples.
  return MonitorFrame(AiInput(
    motion: MotionSample(gx: gx ?? 0, gy: gy ?? 0, gz: gz ?? 0,
      ax: ax ?? 0, ay: ay ?? 0, az: az ?? 0),
    heartRate: hr?.round() ?? 0, spo2: spo2?.round() ?? 0,
    depth: depth ?? 0, submersion: submersion?.round() ?? 0, aquatic: mode != 'LAND'),
    AiPrediction(activity, risk, risk == 'UNKNOWN'
      ? 'Firmware has not supplied a recognized risk prediction.'
      : 'Unverified risk status supplied by the test endpoint. Not a medical diagnosis.'),
    DateTime.now(), battery: battery?.round(), available: available);
}
