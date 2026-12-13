import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:vitasense/connection/monitor_controller.dart';
import 'package:vitasense/emergency/emergency_controller.dart';
import 'package:vitasense/emergency/notifier.dart';
import 'package:vitasense/history/history_repository.dart';
import 'package:vitasense/history/history_store.dart';
import 'package:vitasense/models/ai_prediction.dart';
import 'package:vitasense/models/safety_event.dart';
import 'package:vitasense/models/telemetry.dart';
import 'package:vitasense/settings/settings_controller.dart';
import 'package:vitasense/storage/app_storage.dart';

import 'support.dart';

class _Notifier implements EmergencyNotifier {
  _Notifier(this.confirms);

  final bool confirms;
  int calls = 0;

  @override
  bool get isConfigured => true;

  @override
  Future<bool> send(SafetyEvent event) async {
    calls++;
    return confirms;
  }
}

Future<void> settle() => Future<void>.delayed(Duration.zero);

void main() {
  late MemoryStore store;
  late AppStorage storage;
  late MemoryHistoryStore historyStore;

  setUp(() {
    store = MemoryStore();
    storage = AppStorage(store);
    historyStore = MemoryHistoryStore();
  });

  MonitorController controller(
    FakeSource source, {
    EmergencyController? emergency,
  }) {
    final monitor = MonitorController(
      storage: storage,
      history: HistoryRepository(store: historyStore),
      deviceSourceFactory: (_) => source,
      onSample: emergency?.observe,
      onSourceChanged: emergency?.onSourceReset,
    );
    addTearDown(monitor.dispose);
    return monitor;
  }

  test('starts disconnected with no data and simulation off', () async {
    final monitor = controller(FakeSource([sample()]));
    await monitor.load();
    expect(monitor.mode, MonitorMode.idle);
    expect(monitor.current, isNull);
    expect(monitor.simulating, isFalse);
  });

  test('rejects a public address without connecting', () {
    final monitor = controller(FakeSource([sample()]));
    expect(monitor.connect('http://example.com'), isNotNull);
    expect(monitor.mode, MonitorMode.idle);
  });

  test('a failed read clears values and never falls back to fake data', () async {
    final source = FakeSource([sample(), TimeoutException('slow'), sample()]);
    final monitor = controller(source);
    expect(monitor.connect('192.168.4.1'), isNull);
    await settle();
    expect(monitor.phase, ConnectionPhase.connected);
    expect(monitor.current?.heartRate, 78);

    await monitor.pollNow();
    expect(monitor.current, isNull);
    expect(monitor.phase, ConnectionPhase.reconnecting);
    expect(monitor.mode, MonitorMode.device);
    expect(monitor.error, 'No response from the device in time');
    expect(monitor.history.samples.length, 1);

    await monitor.pollNow();
    expect(monitor.phase, ConnectionPhase.connected);
    expect(monitor.failures, 0);
  });

  test('disconnect stops the source and clears current readings', () async {
    final source = FakeSource([sample()]);
    final monitor = controller(source);
    monitor.connect('192.168.4.1');
    await settle();
    monitor.disconnect();
    expect(source.closed, isTrue);
    expect(monitor.current, isNull);
    expect(monitor.phase, ConnectionPhase.disconnected);
  });

  test('address and history persist and monitoring resumes', () async {
    final first = controller(FakeSource([sample()]));
    first.connect('10.0.0.5');
    await settle();
    await first.flushHistory();

    final second = controller(FakeSource([sample()]));
    await second.load();
    expect(second.endpoint, 'http://10.0.0.5/telemetry');
    expect(second.mode, MonitorMode.device);
    expect(second.history.samples, isNotEmpty);
  });

  test('a disconnected device is not reconnected on the next start', () async {
    final first = controller(FakeSource([sample()]));
    first.connect('10.0.0.5');
    await settle();
    first.disconnect();
    await settle();

    final second = controller(FakeSource([sample()]));
    await second.load();
    expect(second.mode, MonitorMode.idle);
  });

  test('simulated samples are labelled and never stored', () async {
    final monitor = controller(FakeSource([sample()]));
    monitor.setSimulation(true);
    await settle();
    expect(monitor.current?.simulated, isTrue);
    expect(monitor.history.samples, isNotEmpty);
    await monitor.flushHistory();
    expect(historyStore.data['raw'] ?? const {}, isEmpty);
    monitor.setSimulation(false);
    expect(monitor.history.samples, isEmpty);
    expect(monitor.current, isNull);
    expect(monitor.mode, MonitorMode.idle);
  });

  test('readings saved by the previous version are imported once', () async {
    await storage.writeJson(AppStorage.historyKey, [sample().toJson()]);
    final monitor = controller(FakeSource([sample()]));
    await monitor.load();
    expect(monitor.history.samples.single.heartRate, 78);
    expect(store.values.containsKey(AppStorage.historyKey), isFalse);
    expect(historyStore.data['raw'], isNotEmpty);
  });

  test('clearing history empties the database', () async {
    final monitor = controller(FakeSource([sample()]));
    monitor.connect('192.168.4.1');
    await settle();
    await monitor.flushHistory();
    monitor.disconnect();
    await monitor.clearHistory();
    expect(monitor.history.samples, isEmpty);
    expect(historyStore.data, isEmpty);
  });

  test('one event per risk episode, even across a short dropout', () async {
    final emergency = EmergencyController(storage: storage);
    final source = FakeSource([
      sample(risk: RiskLevel.warning),
      sample(risk: RiskLevel.warning),
      const FormatException('bad'),
      sample(risk: RiskLevel.warning),
      sample(risk: RiskLevel.emergency),
    ]);
    final monitor = controller(source, emergency: emergency);
    monitor.connect('192.168.4.1');
    await settle();
    for (var i = 0; i < 3; i++) {
      await monitor.pollNow();
    }
    expect(emergency.events(simulating: false).length, 1);
    await monitor.pollNow();
    expect(emergency.events(simulating: false).length, 2);
    expect(
      emergency.pending(simulating: false)?.risk,
      RiskLevel.emergency,
    );

    final reloaded = EmergencyController(storage: storage);
    await settle();
    await reloaded.load();
    expect(reloaded.events(simulating: false).length, 2);
  });

  test('SOS is never reported as delivered without a service', () async {
    final emergency = EmergencyController(storage: storage);
    final event = await emergency.triggerSos(aquatic: false);
    expect(event.delivery, DeliveryStatus.notSent);
    expect(emergency.sosActive, isTrue);
  });

  test('delivery follows what the service confirms', () async {
    final confirmed = EmergencyController(
      storage: storage,
      notifier: _Notifier(true),
    );
    final unconfirmed = EmergencyController(
      storage: storage,
      notifier: _Notifier(false),
    );
    expect(
      (await confirmed.triggerSos(aquatic: false)).delivery,
      DeliveryStatus.delivered,
    );
    expect(
      (await unconfirmed.triggerSos(aquatic: false)).delivery,
      DeliveryStatus.failed,
    );
  });

  test('simulated emergencies are never sent or stored', () async {
    final notifier = _Notifier(true);
    final emergency = EmergencyController(
      storage: storage,
      notifier: notifier,
    );
    final simulated = Telemetry(
      timestamp: DateTime.now(),
      aquatic: true,
      origin: TelemetryOrigin.simulation,
    );
    emergency.observe(
      simulated,
      AiPrediction(
        timestamp: simulated.timestamp,
        simulated: true,
        risk: RiskLevel.emergency,
      ),
    );
    await settle();
    expect(emergency.events(simulating: true).length, 1);
    expect(emergency.events(simulating: false), isEmpty);
    expect(notifier.calls, 0);
    expect(store.values.containsKey(AppStorage.eventsKey), isFalse);
  });

  test('settings persist and legacy appearance is migrated', () async {
    store.values[AppStorage.legacyAppearanceKey] = 'false';
    final settings = SettingsController(storage);
    await settings.load();
    expect(settings.night, isFalse);
    settings.setNight(true);
    settings.setChannel('WhatsApp');
    await settle();

    final reloaded = SettingsController(storage);
    await reloaded.load();
    expect(reloaded.night, isTrue);
    expect(reloaded.channel, 'WhatsApp');
  });
}
