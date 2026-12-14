import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vitasense/app.dart';
import 'package:vitasense/app_scope.dart';
import 'package:vitasense/connection/monitor_controller.dart';
import 'package:vitasense/history/history_store.dart';
import 'package:vitasense/models/ai_prediction.dart';
import 'package:vitasense/models/safety_event.dart';
import 'package:vitasense/models/telemetry.dart';
import 'package:vitasense/profile/profile_controller.dart';
import 'package:vitasense/profile/user_profile.dart';
import 'package:vitasense/storage/app_storage.dart';
import 'package:vitasense/ui/widgets/trend_chart.dart';

import 'support.dart';

const _simulationLabel = 'SIMULATED DATA • not from a device';

Future<AppServices> pumpApp(
  WidgetTester tester, {
  List<Object>? readings,
  Size size = const Size(420, 900),
  UserProfile? profile,
  bool emptyProfile = false,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final profileStore = MemoryStore();
  if (!emptyProfile) {
    profileStore.values[kProfileKey] = jsonEncode(
      (profile ?? completeProfile()).toJson(),
    );
  }
  final services = await AppServices.create(
    store: MemoryStore(),
    profileStore: profileStore,
    historyStore: MemoryHistoryStore(),
    deviceSourceFactory: (_) => FakeSource(readings ?? [sample()]),
  );
  await tester.pumpWidget(PrediVitApp(services: services));
  await tester.pumpAndSettle();
  return services;
}

Future<void> connect(WidgetTester tester, AppServices services) async {
  services.monitor.connect('192.168.4.1');
  await tester.pumpAndSettle();
}

Future<void> confirmAlertDismiss(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('alert-dismiss')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('dismiss-confirm')));
  await tester.pumpAndSettle();
}

/// Marks every alert as seen, so that none floats over the control under test.
Future<void> clearAlerts(WidgetTester tester, AppServices services) async {
  for (final event in services.emergency.queue(simulating: false)) {
    services.emergency.review(event);
  }
  await tester.pumpAndSettle();
}

Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> openTab(WidgetTester tester, String label) async {
  await tester.tap(find.byKey(Key('nav-${label.toLowerCase()}')));
  await tester.pumpAndSettle();
}

const _ranges = ['day', 'week', 'month', 'year', 'live'];

const _cards = {
  'card-heart-rate': 'Heart rate',
  'card-spo2': 'Blood oxygen (SpO₂)',
  'card-activity': 'Activity',
  'card-gyroscope': 'Gyroscope',
};

void main() {
  setUpAll(loadAppFont);

  testWidgets('dashboard without a device claims nothing', (tester) async {
    final services = await pumpApp(tester);
    expect(find.textContaining('—'), findsWidgets);
    expect(find.text('Disconnected'), findsOneWidget);
    expect(find.textContaining('Connected'), findsNothing);
    expect(
      tester.widget<Text>(find.byKey(const Key('health-title'))).data,
      'Unavailable',
    );
    expect(find.text('Normal'), findsNothing);
    expect(find.text('No Fall'), findsNothing);
    expect(find.text(_simulationLabel), findsNothing);
    expect(find.byType(TextField), findsNothing);
    expect(services.monitor.simulating, isFalse);
  });

  testWidgets('a failing device puts no error on the dashboard', (
    tester,
  ) async {
    final services = await pumpApp(
      tester,
      readings: [const FormatException('bad')],
    );
    await connect(tester, services);
    expect(services.monitor.error, isNotNull);
    expect(find.textContaining('Invalid'), findsNothing);
    expect(find.text('Wi-Fi Connected'), findsNothing);
    expect(find.textContaining('—'), findsWidgets);
  });

  testWidgets('live readings fill the health and fall cards', (tester) async {
    final services = await pumpApp(
      tester,
      readings: [sample(fallDetected: false)],
    );
    await connect(tester, services);
    expect(find.text('Wi-Fi Connected'), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key('health-title'))).data,
      'Normal',
    );
    expect(find.text('No Fall'), findsOneWidget);
  });

  testWidgets('dashboard cards and navigation keep the approved order', (
    tester,
  ) async {
    await pumpApp(tester);
    Offset at(String key) => tester.getTopLeft(find.byKey(Key(key)));
    expect(at('card-health').dy, lessThan(at('card-heart-rate').dy));
    expect(at('card-heart-rate').dx, lessThan(at('card-spo2').dx));
    expect(at('card-heart-rate').dy, lessThan(at('card-activity').dy));
    expect(at('card-activity').dx, lessThan(at('card-fall').dx));
    expect(at('card-activity').dy, lessThan(at('card-trends').dy));
    expect(at('card-trends').dy, lessThan(at('card-gyroscope').dy));
    expect(at('card-gyroscope').dx, lessThan(at('card-alerts').dx));

    final tabs = [
      for (final name in ['home', 'movement', 'ai', 'history', 'settings'])
        at('nav-$name').dx,
    ];
    expect(tabs, [...tabs]..sort());
    expect(find.textContaining('Aquatic'), findsNothing);
  });

  testWidgets('connecting requires a complete profile', (tester) async {
    final services = await pumpApp(tester, emptyProfile: true);
    await openTab(tester, 'Settings');
    expect(find.text('Incomplete • 0%'), findsOneWidget);
    await tapVisible(tester, find.byKey(const Key('open-device-connection')));
    expect(find.byKey(const Key('profile-required')), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('endpoint-field')),
      '192.168.4.1',
    );
    await tapVisible(tester, find.text('Connect'));
    expect(services.monitor.current, isNull);
    await tester.tap(find.byKey(const Key('complete-profile-dialog')));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Personal Profile'), findsOneWidget);
  });

  testWidgets('SOS works without a profile', (tester) async {
    final services = await pumpApp(tester, emptyProfile: true);
    await tapVisible(tester, find.text('Emergency SOS'));
    await tester.tap(find.text('Trigger SOS'));
    await tester.pumpAndSettle();
    expect(services.emergency.events(simulating: false), hasLength(1));
  });

  testWidgets('the profile form saves, shows BMI and excludes "None"', (
    tester,
  ) async {
    final services = await pumpApp(tester, emptyProfile: true);
    await openTab(tester, 'Settings');
    await tapVisible(tester, find.byKey(const Key('open-profile')));

    await tester.enterText(
      find.byKey(const Key('profile-name')),
      'Test Person',
    );
    await tester.ensureVisible(find.byKey(const Key('profile-height')));
    await tester.enterText(find.byKey(const Key('profile-height')), '175');
    await tester.enterText(find.byKey(const Key('profile-weight')), '70');
    await tester.pumpAndSettle();
    expect(find.text('BMI 22.9'), findsOneWidget);

    expect(find.byKey(const Key('gender-male')), findsOneWidget);
    expect(find.byKey(const Key('gender-female')), findsOneWidget);
    expect(find.byKey(const Key('gender-other')), findsNothing);
    expect(find.byKey(const Key('gender-undisclosed')), findsNothing);
    expect(find.text('Have you had a fall before?'), findsNothing);

    const details = Key('profile-fainting-details');
    expect(find.byKey(details), findsNothing);
    await tapVisible(tester, find.byKey(const Key('fainting-notSure')));
    expect(find.byKey(details), findsNothing);
    await tapVisible(tester, find.byKey(const Key('fainting-yes')));
    await tester.ensureVisible(find.byKey(details));
    await tester.enterText(find.byKey(details), 'Twice this year');

    await tapVisible(tester, find.byKey(const Key('condition-none')));
    await tapVisible(tester, find.byKey(const Key('condition-asthma')));
    await tapVisible(tester, find.byKey(const Key('profile-save')));

    final saved = services.profile.profile;
    expect(saved.conditions, {Condition.asthma});
    expect(saved.fainting, Fainting.yes);
    expect(saved.faintingDetails, 'Twice this year');
    expect(saved.gender, isNull);
    expect(saved.heightCm, 175);
    expect(saved.isComplete, isFalse);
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

  testWidgets('every metric screen has an empty state for all ranges', (
    tester,
  ) async {
    await pumpApp(tester);
    for (final key in _cards.keys) {
      await tapVisible(tester, find.byKey(Key(key)));
      expect(find.text('No measurement recorded yet'), findsOneWidget);
      for (final range in _ranges) {
        await tapVisible(tester, find.byKey(Key('range-$range')));
        expect(tester.takeException(), isNull);
        expect(find.byType(TrendChart), findsNothing);
      }
      await tester.pageBack();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('earlier periods show their own readings and tooltips', (
    tester,
  ) async {
    final services = await pumpApp(tester);
    final now = DateTime.now();
    services.monitor.history.record(
      sample(at: DateTime(now.year, now.month, now.day - 1, 12), heartRate: 61),
    );

    await tapVisible(tester, find.byKey(const Key('card-heart-rate')));
    expect(find.textContaining('Today'), findsWidgets);
    expect(find.text('61 BPM'), findsNothing);

    await tapVisible(tester, find.byKey(const Key('period-previous')));
    expect(find.text('61 BPM'), findsNWidgets(2));
    expect(find.byKey(const Key('chart-tooltip')), findsNothing);
    await tapVisible(tester, find.byType(TrendChart));
    expect(find.byKey(const Key('chart-tooltip')), findsOneWidget);
    expect(find.textContaining('Average: 61 BPM'), findsOneWidget);

    await tapVisible(tester, find.byKey(const Key('period-next')));
    expect(find.text('61 BPM'), findsNothing);
  });

  testWidgets('the user sets the limit that lists readings', (tester) async {
    final services = await pumpApp(tester);
    await connect(tester, services);
    await tapVisible(tester, find.byKey(const Key('card-heart-rate')));
    expect(find.textContaining('No limit set'), findsOneWidget);

    await tapVisible(tester, find.byKey(const Key('set-limits')));
    await tester.enterText(find.byKey(const Key('limit-field-1')), '70');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(services.settings.heartRateHigh, 70);
    expect(find.text('Highest 78 BPM'), findsOneWidget);
  });

  testWidgets('gyroscope shows the three signed axis values', (tester) async {
    final services = await pumpApp(tester);
    await connect(tester, services);
    await tapVisible(tester, find.byKey(const Key('card-gyroscope')));
    expect(find.text('1.5'), findsOneWidget);
    expect(find.text('-2.5'), findsOneWidget);
    expect(find.text('3.5'), findsOneWidget);
    expect(find.textContaining('accel'), findsNothing);

    FilterChip chip() =>
        tester.widget<FilterChip>(find.byKey(const Key('axis-x')));
    expect(chip().selected, isTrue);
    await tapVisible(tester, find.byKey(const Key('axis-x')));
    expect(chip().selected, isFalse);
  });

  testWidgets('the theme toggle switches between night and day', (tester) async {
    final services = await pumpApp(tester);
    Brightness brightness() =>
        Theme.of(tester.element(find.byKey(const Key('bottom-bar')))).brightness;
    expect(brightness(), Brightness.dark);
    await tester.tap(find.byKey(const Key('theme-toggle')));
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
    expect(services.monitor.phase, ConnectionPhase.connected);
    expect(find.text('Wi-Fi Connected'), findsOneWidget);
    expect(services.monitor.endpoint, 'http://192.168.4.1/telemetry');

    await tapVisible(tester, find.text('Disconnect'));
    expect(services.monitor.phase, ConnectionPhase.disconnected);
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

  testWidgets('an alert stays until the user acts on it', (tester) async {
    final services = await pumpApp(tester);
    await services.emergency.triggerSos();
    await tester.pumpAndSettle();
    await tester.pump(const Duration(hours: 1));
    await openTab(tester, 'Settings');
    expect(find.byKey(const Key('event-banner')), findsOneWidget);
    expect(
      find.text('Recorded on this phone • No message sent'),
      findsOneWidget,
    );

    await confirmAlertDismiss(tester);
    expect(find.byKey(const Key('event-banner')), findsNothing);
    expect(services.emergency.events(simulating: false).single.reviewed, isTrue);
  });

  testWidgets('a dismissed alert returns only for a new event', (tester) async {
    final services = await pumpApp(
      tester,
      readings: [sample(risk: RiskLevel.warning)],
    );
    await connect(tester, services);
    await confirmAlertDismiss(tester);
    await services.monitor.pollNow();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('event-banner')), findsNothing);

    await services.emergency.triggerSos();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('event-banner')), findsOneWidget);
  });

  testWidgets('queued alerts show one at a time, emergencies first', (
    tester,
  ) async {
    final services = await pumpApp(tester);
    services.emergency.observe(
      sample(risk: RiskLevel.warning),
      AiPrediction(
        risk: RiskLevel.warning,
        timestamp: DateTime.now(),
        simulated: false,
      ),
    );
    await services.emergency.triggerSos();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('event-banner')), findsOneWidget);
    expect(find.text('+1 more alert'), findsOneWidget);
    expect(find.text('EMERGENCY'), findsOneWidget);

    await confirmAlertDismiss(tester);
    expect(find.text('WARNING'), findsOneWidget);
    await confirmAlertDismiss(tester);
    expect(find.byKey(const Key('event-banner')), findsNothing);
  });

  testWidgets('the alert floats without moving the dashboard', (tester) async {
    final services = await pumpApp(tester);
    const keys = [
      'card-health',
      'card-heart-rate',
      'card-activity',
      'card-alerts',
    ];
    List<Offset> positions() => [
      for (final key in keys) tester.getTopLeft(find.byKey(Key(key))),
    ];
    // The dashboard is scaled to the screen, so positions carry floating-point
    // noise. A real shift would be far larger than this.
    final unmoved = lessThan(0.001);

    final before = positions().first;
    await services.emergency.triggerSos();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('event-banner')), findsOneWidget);
    expect((positions().first - before).distance, unmoved);

    // With the SOS still active, removing only the alert moves nothing.
    final withAlert = positions();
    await clearAlerts(tester, services);
    expect(find.byKey(const Key('event-banner')), findsNothing);
    expect(services.emergency.sosActive, isTrue);
    final without = positions();
    for (var i = 0; i < keys.length; i++) {
      expect((without[i] - withAlert[i]).distance, unmoved, reason: keys[i]);
    }
  });

  testWidgets('Cancel keeps the alert, and swiping does not remove it', (
    tester,
  ) async {
    final services = await pumpApp(tester);
    await services.emergency.triggerSos();
    await tester.pumpAndSettle();
    final banner = find.byKey(const Key('event-banner'));

    await tester.drag(banner, const Offset(400, 0));
    await tester.drag(banner, const Offset(0, -200));
    await tester.pumpAndSettle();
    expect(banner, findsOneWidget);

    await tester.tap(find.byKey(const Key('alert-dismiss')));
    await tester.pumpAndSettle();
    expect(find.text('Dismiss alert?'), findsOneWidget);
    expect(
      find.text(
        'Are you sure you want to dismiss this notification? You can still '
        'review this event in History.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('dismiss-cancel')));
    await tester.pumpAndSettle();
    expect(banner, findsOneWidget);
    expect(services.emergency.events(simulating: false).single.reviewed, isFalse);
  });

  testWidgets('dismissing keeps the record and the active SOS', (tester) async {
    final services = await pumpApp(tester);
    await services.emergency.triggerSos();
    await tester.pumpAndSettle();
    await confirmAlertDismiss(tester);

    expect(find.byKey(const Key('event-banner')), findsNothing);
    expect(services.emergency.events(simulating: false), hasLength(1));
    expect(services.emergency.sosActive, isTrue);
    expect(
      tester.widget<Text>(find.byKey(const Key('health-title'))).data,
      'Critical',
    );
  });

  testWidgets('View opens that event without asking', (tester) async {
    final services = await pumpApp(tester);
    await services.emergency.triggerSos();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('alert-view')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('dismiss-dialog')), findsNothing);
    expect(find.widgetWithText(AppBar, 'Event details'), findsOneWidget);
    expect(find.text('Manual SOS'), findsWidgets);
    expect(find.byKey(const Key('event-banner')), findsNothing);
    expect(services.emergency.events(simulating: false).single.reviewed, isTrue);
  });

  for (final night in [false, true]) {
    testWidgets('alert and dialog fit a narrow screen, night: $night', (
      tester,
    ) async {
      final services = await pumpApp(tester, size: const Size(320, 568));
      services.settings.setNight(night);
      await services.emergency.triggerSos();
      services.emergency.observe(
        sample(risk: RiskLevel.warning),
        AiPrediction(
          risk: RiskLevel.warning,
          timestamp: DateTime.now(),
          simulated: false,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.tap(find.byKey(const Key('alert-dismiss')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.byKey(const Key('dismiss-confirm')));
      await tester.pumpAndSettle();
      // The warning queued behind the SOS is shown next.
      expect(find.text('WARNING'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the alert fits narrow and wide screens', (tester) async {
    for (final size in const [Size(320, 568), Size(1600, 900)]) {
      final services = await pumpApp(tester, size: size);
      await services.emergency.triggerSos();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final width = tester.getSize(find.byKey(const Key('event-banner'))).width;
      expect(width, lessThanOrEqualTo(406));
      expect(width, lessThan(size.width));
      await tester.pumpWidget(const SizedBox());
    }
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
      await clearAlerts(tester, services);
      for (final key in _cards.keys) {
        await tapVisible(tester, find.byKey(Key(key)));
        for (final range in _ranges) {
          await tapVisible(tester, find.byKey(Key('range-$range')));
          expect(tester.takeException(), isNull);
        }
        await tester.pageBack();
        await tester.pumpAndSettle();
      }
      for (final tab in ['Home', 'Movement', 'AI', 'History', 'Settings']) {
        await openTab(tester, tab);
        expect(tester.takeException(), isNull);
      }
      await tapVisible(tester, find.byKey(const Key('open-device-connection')));
      expect(tester.takeException(), isNull);
    });
  }
}
