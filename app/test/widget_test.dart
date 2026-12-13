import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vitasense/app.dart';
import 'package:vitasense/app_scope.dart';
import 'package:vitasense/models/safety_event.dart';
import 'package:vitasense/models/telemetry.dart';
import 'package:vitasense/storage/app_storage.dart';

import 'support.dart';

const _simulationLabel = 'SIMULATED DATA • not from a device';

Future<AppServices> pumpApp(
  WidgetTester tester, {
  List<Object>? readings,
  Size size = const Size(420, 900),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final services = await AppServices.create(
    store: MemoryStore(),
    deviceSourceFactory: (_) => FakeSource(readings ?? [sample()]),
  );
  await tester.pumpWidget(VitaSenseApp(services: services));
  await tester.pumpAndSettle();
  return services;
}

Future<void> connect(WidgetTester tester, AppServices services) async {
  services.monitor.connect('192.168.4.1');
  await tester.pumpAndSettle();
}

Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> openTab(WidgetTester tester, String label) async {
  await tester.tap(find.widgetWithText(NavigationDestination, label));
  await tester.pumpAndSettle();
}

const _cards = {
  'card-heart-rate': 'Heart rate',
  'card-spo2': 'Blood oxygen (SpO₂)',
  'card-activity': 'Activity',
  'card-battery': 'Battery',
  'card-gyroscope': 'Gyroscope',
};

void main() {
  testWidgets('disconnected dashboard invents nothing', (tester) async {
    final services = await pumpApp(tester);
    expect(find.text('DEVICE DISCONNECTED'), findsOneWidget);
    expect(find.text('Unavailable'), findsWidgets);
    expect(find.text('78'), findsNothing);
    expect(find.text(_simulationLabel), findsNothing);
    expect(find.textContaining('DEMO'), findsNothing);
    expect(find.byType(TextField), findsNothing);
    expect(services.monitor.simulating, isFalse);
  });

  testWidgets('every dashboard metric opens its detail screen', (tester) async {
    final services = await pumpApp(tester);
    await connect(tester, services);
    for (final entry in _cards.entries) {
      await tapVisible(tester, find.byKey(Key(entry.key)));
      expect(find.widgetWithText(AppBar, entry.value), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('gyroscope shows the three signed axis values', (tester) async {
    final services = await pumpApp(tester);
    await connect(tester, services);
    await tapVisible(tester, find.byKey(const Key('card-gyroscope')));
    expect(find.text('1.5'), findsOneWidget);
    expect(find.text('-2.5'), findsOneWidget);
    expect(find.text('3.5'), findsOneWidget);
    expect(find.textContaining('accel'), findsNothing);
  });

  testWidgets('the theme toggle switches between night and day', (tester) async {
    final services = await pumpApp(tester);
    Brightness brightness() =>
        Theme.of(tester.element(find.byType(NavigationBar))).brightness;
    expect(brightness(), Brightness.dark);
    await tester.tap(find.byKey(const Key('theme-day')));
    await tester.pumpAndSettle();
    expect(brightness(), Brightness.light);
    expect(services.settings.night, isFalse);
  });

  testWidgets('connect and disconnect from Settings', (tester) async {
    final services = await pumpApp(tester);
    await openTab(tester, 'Settings');
    await tapVisible(tester, find.byKey(const Key('open-device-connection')));

    await tester.enterText(
      find.byKey(const Key('endpoint-field')),
      'example.com',
    );
    await tapVisible(tester, find.text('Connect'));
    expect(find.textContaining('Enter a private IPv4'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('endpoint-field')),
      '192.168.4.1',
    );
    await tapVisible(tester, find.text('Connect'));
    expect(find.text('Connected'), findsOneWidget);
    expect(services.monitor.endpoint, 'http://192.168.4.1/telemetry');

    await tapVisible(tester, find.text('Disconnect'));
    expect(find.text('Disconnected'), findsOneWidget);
    expect(services.monitor.current, isNull);
  });

  testWidgets('simulation is opt-in and clearly labelled', (tester) async {
    final services = await pumpApp(tester);
    await openTab(tester, 'Settings');
    await tapVisible(tester, find.byKey(const Key('simulation-switch')));
    expect(services.monitor.simulating, isTrue);
    expect(find.text(_simulationLabel), findsOneWidget);

    await openTab(tester, 'AI');
    expect(find.text('Simulated results (no real model)'), findsOneWidget);
    expect(find.text('Not provided'), findsOneWidget);
  });

  testWidgets('AI tab says when no model is reporting', (tester) async {
    final services = await pumpApp(
      tester,
      readings: [sample(risk: RiskLevel.unknown, activity: null)],
    );
    await connect(tester, services);
    await openTab(tester, 'AI');
    expect(find.text('Awaiting model integration'), findsOneWidget);
    expect(find.text('None yet'), findsOneWidget);
  });

  testWidgets('abnormal event shows a banner that opens it', (tester) async {
    final services = await pumpApp(
      tester,
      readings: [sample(risk: RiskLevel.warning, activity: 'Potential fall')],
    );
    await connect(tester, services);
    expect(find.byKey(const Key('event-banner')), findsOneWidget);
    await tester.tap(find.text('View'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Event details'), findsOneWidget);
    expect(find.byKey(const Key('event-banner')), findsNothing);
  });

  testWidgets('SOS needs confirmation and claims no delivery', (tester) async {
    final services = await pumpApp(tester);

    await tapVisible(tester, find.text('Emergency SOS'));
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(services.emergency.events(simulating: false), isEmpty);

    await tapVisible(tester, find.text('Emergency SOS'));
    await tester.tap(find.text('Trigger SOS'));
    await tester.pumpAndSettle();
    final event = services.emergency.events(simulating: false).single;
    expect(event.delivery, DeliveryStatus.notSent);
    expect(find.textContaining('No message was delivered'), findsOneWidget);
  });

  for (final size in const [Size(320, 568), Size(420, 900), Size(1200, 800)]) {
    testWidgets('no layout errors at $size', (tester) async {
      final services = await pumpApp(
        tester,
        size: size,
        readings: [sample(risk: RiskLevel.warning)],
      );
      await connect(tester, services);
      for (final key in _cards.keys) {
        await tapVisible(tester, find.byKey(Key(key)));
        expect(tester.takeException(), isNull);
        await tester.pageBack();
        await tester.pumpAndSettle();
      }
      for (final tab in ['Aquatic', 'AI', 'History', 'Settings']) {
        await openTab(tester, tab);
        expect(tester.takeException(), isNull);
      }
      await tapVisible(tester, find.byKey(const Key('open-device-connection')));
      expect(tester.takeException(), isNull);
    });
  }
}
