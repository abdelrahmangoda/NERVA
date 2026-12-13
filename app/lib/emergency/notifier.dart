import '../models/safety_event.dart';

/// Integration point for Telegram, WhatsApp or a backend.
abstract class EmergencyNotifier {
  bool get isConfigured;

  /// Completes with true only when the service CONFIRMS delivery.
  Future<bool> send(SafetyEvent event);
}

/// Used until a messaging service is integrated: nothing is ever sent.
class UnconfiguredNotifier implements EmergencyNotifier {
  const UnconfiguredNotifier();

  @override
  bool get isConfigured => false;

  @override
  Future<bool> send(SafetyEvent event) async => false;
}
