import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/ai_prediction.dart';
import '../models/safety_event.dart';
import '../models/telemetry.dart';
import '../storage/app_storage.dart';
import 'notifier.dart';

const int _maxEvents = 100;
const Duration _episodeMemory = Duration(seconds: 30);

/// Turns reported risk into events, and handles manual SOS.
class EmergencyController extends ChangeNotifier {
  EmergencyController({
    required AppStorage storage,
    this.notifier = const UnconfiguredNotifier(),
    this.sendTimeout = const Duration(seconds: 15),
  }) : _storage = storage;

  final AppStorage _storage;
  final EmergencyNotifier notifier;
  final Duration sendTimeout;

  final List<SafetyEvent> _events = [];
  RiskLevel _lastRisk = RiskLevel.unknown;
  DateTime? _lastRiskAt;
  bool _sosActive = false;
  int _sequence = 0;

  bool get sosActive => _sosActive;

  Future<void> load() async {
    final saved = await _storage.readJson(AppStorage.eventsKey);
    if (saved is! List) return;
    _events.addAll(
      saved.map(SafetyEvent.fromJson).whereType<SafetyEvent>().take(_maxEvents),
    );
  }

  /// Newest first. Simulated events appear only while simulating.
  List<SafetyEvent> events({required bool simulating}) =>
      _events.where((event) => simulating || !event.simulated).toList();

  SafetyEvent? byId(String id) {
    for (final event in _events) {
      if (event.id == id) return event;
    }
    return null;
  }

  /// Unreviewed events in the order they are notified: emergencies first, then
  /// warnings, newest first within each.
  List<SafetyEvent> queue({required bool simulating}) {
    final visible = events(simulating: simulating);
    return [
      for (final level in [RiskLevel.emergency, RiskLevel.warning])
        ...visible.where((event) => !event.reviewed && event.risk == level),
    ];
  }

  /// The event to notify now.
  SafetyEvent? pending({required bool simulating}) {
    final items = queue(simulating: simulating);
    return items.isEmpty ? null : items.first;
  }

  /// Records an event when the reported risk changes to an abnormal level. A
  /// short dropout does not repeat the same event.
  void observe(Telemetry sample, AiPrediction? prediction) {
    final risk = prediction?.risk ?? RiskLevel.unknown;
    final previousAt = _lastRiskAt;
    final expired =
        previousAt == null ||
        sample.timestamp.difference(previousAt) > _episodeMemory;
    final isNew = risk.isAbnormal && (expired || risk != _lastRisk);
    _lastRisk = risk;
    _lastRiskAt = sample.timestamp;
    if (!isNew) return;

    String value(Object? reading, String unit) =>
        reading == null ? 'unavailable' : '$reading $unit';
    _record(
      SafetyEvent(
        id: _nextId(),
        title: prediction?.activity ?? '${risk.wire} reported',
        risk: risk,
        time: sample.timestamp,
        aquatic: sample.aquatic,
        simulated: sample.simulated,
        heartRate: sample.heartRate,
        spo2: sample.spo2,
        details:
            'Risk level reported by ${sample.simulated ? 'the simulation' : 'the device'}. '
            'Not a medical diagnosis.\n'
            'Heart rate: ${value(sample.heartRate, 'BPM')}\n'
            'SpO₂: ${value(sample.spo2, '%')}\n'
            'Depth: ${value(sample.depth?.toStringAsFixed(1), 'm')}\n'
            'Submersion: ${value(sample.submersion, 's')}',
      ),
    );
  }

  /// Called when the data source changes: starts a new risk episode and drops
  /// any simulated events.
  void onSourceReset() {
    _lastRisk = RiskLevel.unknown;
    _lastRiskAt = null;
    if (_events.any((event) => event.simulated)) {
      _events.removeWhere((event) => event.simulated);
      notifyListeners();
    }
  }

  /// Records a manual SOS. A manual SOS is a real user action even while
  /// telemetry is simulated. Completes once delivery is resolved.
  Future<SafetyEvent> triggerSos({required bool aquatic}) async {
    final event = SafetyEvent(
      id: _nextId(),
      title: 'Manual SOS',
      risk: RiskLevel.emergency,
      time: DateTime.now(),
      aquatic: aquatic,
      manual: true,
      details: 'SOS triggered by the user on this phone.',
    );
    _sosActive = true;
    await _record(event);
    return event;
  }

  void resetSos() {
    if (!_sosActive) return;
    _sosActive = false;
    notifyListeners();
  }

  void review(SafetyEvent event) {
    if (event.reviewed) return;
    event.reviewed = true;
    _changed(event);
  }

  void advance(SafetyEvent event) {
    if (event.response == EventResponse.resolved) return;
    event.reviewed = true;
    event.response = event.response == EventResponse.open
        ? EventResponse.acknowledged
        : EventResponse.resolved;
    _changed(event);
  }

  /// Removes everything currently visible in history.
  void clear({required bool simulating}) {
    _events.removeWhere((event) => simulating || !event.simulated);
    _sosActive = false;
    _save();
    notifyListeners();
  }

  String _nextId() =>
      '${DateTime.now().microsecondsSinceEpoch}-${_sequence++}';

  Future<void> _record(SafetyEvent event) {
    _events.insert(0, event);
    // Cap stored and simulated events separately.
    final sameKind = _events
        .where((other) => other.simulated == event.simulated)
        .toList();
    if (sameKind.length > _maxEvents) _events.remove(sameKind.last);
    _changed(event);
    return _deliver(event);
  }

  Future<void> _deliver(SafetyEvent event) async {
    if (event.risk != RiskLevel.emergency ||
        event.simulated ||
        !notifier.isConfigured) {
      return;
    }
    event.delivery = DeliveryStatus.pending;
    _changed(event);
    var confirmed = false;
    try {
      confirmed = await notifier.send(event).timeout(sendTimeout);
    } catch (error) {
      debugPrint('Emergency notification failed: $error');
    }
    event.delivery = confirmed
        ? DeliveryStatus.delivered
        : DeliveryStatus.failed;
    _changed(event);
  }

  void _changed(SafetyEvent event) {
    if (!event.simulated) _save();
    notifyListeners();
  }

  void _save() {
    _storage.writeJson(
      AppStorage.eventsKey,
      _events
          .where((event) => !event.simulated)
          .map((event) => event.toJson())
          .toList(),
    );
  }
}
