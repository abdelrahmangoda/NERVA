import 'telemetry.dart';

/// Whether an emergency message reached anyone.
enum DeliveryStatus {
  notSent('No message sent'),
  pending('Sending, not yet confirmed'),
  delivered('Delivery confirmed'),
  failed('Delivery not confirmed');

  const DeliveryStatus(this.label);
  final String label;
}

enum EventResponse {
  open('New'),
  acknowledged('Acknowledged'),
  resolved('Resolved');

  const EventResponse(this.label);
  final String label;
}

/// A warning, emergency or manual SOS kept in the event history.
class SafetyEvent {
  SafetyEvent({
    required this.id,
    required this.title,
    required this.risk,
    required this.time,
    required this.details,
    this.heartRate,
    this.spo2,
    this.manual = false,
    this.simulated = false,
    this.reviewed = false,
    this.response = EventResponse.open,
    this.delivery = DeliveryStatus.notSent,
  });

  final String id;
  final String title;
  final RiskLevel risk;
  final DateTime time;
  final String details;

  /// Readings at the moment of the event, when the device reported them.
  final int? heartRate;
  final int? spo2;
  final bool manual;

  /// Simulated events are never stored or sent anywhere.
  final bool simulated;

  bool reviewed;
  EventResponse response;
  DeliveryStatus delivery;

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'risk': risk.wire,
    'time': time.toIso8601String(),
    'details': details,
    'hr': ?heartRate,
    'spo2': ?spo2,
    'manual': manual,
    'reviewed': reviewed,
    'response': response.name,
    'delivery': delivery.name,
  };

  /// Events saved by earlier versions list readings the app no longer has.
  static String _withoutRetiredReadings(String details) => details
      .split('\n')
      .where(
        (line) =>
            !line.startsWith('Depth:') && !line.startsWith('Submersion:'),
      )
      .join('\n');

  static SafetyEvent? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = json['id'];
    final title = json['title'];
    final details = json['details'];
    final rawTime = json['time'];
    if (id is! String ||
        title is! String ||
        details is! String ||
        rawTime is! String) {
      return null;
    }
    final time = DateTime.tryParse(rawTime);
    if (time == null) return null;
    var delivery = DeliveryStatus.values.firstWhere(
      (status) => status.name == json['delivery'],
      orElse: () => DeliveryStatus.notSent,
    );
    // The app closed before the service answered, so nothing was confirmed.
    if (delivery == DeliveryStatus.pending) delivery = DeliveryStatus.failed;
    return SafetyEvent(
      id: id,
      title: title,
      risk: RiskLevel.fromWire(json['risk']),
      time: time,
      details: _withoutRetiredReadings(details),
      heartRate: json['hr'] is int ? json['hr'] as int : null,
      spo2: json['spo2'] is int ? json['spo2'] as int : null,
      manual: json['manual'] == true,
      reviewed: json['reviewed'] == true,
      response: EventResponse.values.firstWhere(
        (value) => value.name == json['response'],
        orElse: () => EventResponse.open,
      ),
      delivery: delivery,
    );
  }
}
