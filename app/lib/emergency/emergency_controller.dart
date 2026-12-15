import 'dart:async';

import 'package:flutter/foundation.dart';

import '../health/status.dart';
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
    required this._storage,
    this.notifier = const UnconfiguredNotifier(),
    this.sendTimeout = const Duration(seconds: 15),
  });

  final AppStorage _storage;
  final EmergencyNotifier notifier;
  final Duration sendTimeout;
  void Function(bool active)? onSosChanged;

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
    final reported = prediction?.risk ?? RiskLevel.unknown;
    final fell = sample.fallDetected == true;
    final (vRisk, vReason) = vitalRisk(sample);

    var risk = reported;
    if (fell && !risk.isAbnormal) risk = RiskLevel.warning;
    if (vRisk == RiskLevel.emergency) {
      risk = RiskLevel.emergency;
    } else if (vRisk == RiskLevel.warning && !risk.isAbnormal) {
      risk = RiskLevel.warning;
    }

    final previousAt = _lastRiskAt;
    final expired =
        previousAt == null ||
        sample.timestamp.difference(previousAt) > _episodeMemory;
    final isNew = risk.isAbnormal && (expired || risk != _lastRisk);
    final recovered = !risk.isAbnormal && _lastRisk.isAbnormal;
    final downgraded =
        risk == RiskLevel.warning && _lastRisk == RiskLevel.emergency;
    _lastRisk = risk;
    _lastRiskAt = sample.timestamp;

    if (recovered || downgraded) {
      var changed = false;
      for (final event in _events) {
        if (!event.manual &&
            !event.reviewed &&
            event.simulated == sample.simulated) {
          event.reviewed = true;
          if (recovered) event.response = EventResponse.resolved;
          changed = true;
        }
      }
      if (changed) {
        if (!sample.simulated) _save();
        notifyListeners();
      }
    }
    if (!isNew) return;

    String value(Object? reading, String unit) =>
        reading == null ? 'unavailable' : '$reading $unit';
    final title = vReason != null && reported != RiskLevel.emergency
        ? vReason
        : fell && !reported.isAbnormal
            ? 'Fall detected'
            : prediction?.activity ?? '${risk.wire} reported';
    _record(
      SafetyEvent(
        id: _nextId(),
        title: title,
        risk: risk,
        time: sample.timestamp,
        simulated: sample.simulated,
        heartRate: sample.heartRate,
        spo2: sample.spo2,
        details:
            '${vReason ?? (fell && !reported.isAbnormal ? 'Fall flag' : 'Risk level')} '
            'reported by ${sample.simulated ? 'the simulation' : 'the device'}. '
            'Not a medical diagnosis.\n'
            'Heart rate: ${value(sample.heartRate, 'BPM')}\n'
            'SpO₂: ${value(sample.spo2, '%')}',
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
  Future<SafetyEvent> triggerSos() async {
    final event = SafetyEvent(
      id: _nextId(),
      title: 'Manual SOS',
      risk: RiskLevel.emergency,
      time: DateTime.now(),
      manual: true,
      details: 'SOS triggered by the user on this phone.',
    );
    _sosActive = true;
    onSosChanged?.call(true);
    await _record(event);
    return event;
  }

  void resetSos() {
    if (!_sosActive) return;
    _sosActive = false;
    onSosChanged?.call(false);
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
