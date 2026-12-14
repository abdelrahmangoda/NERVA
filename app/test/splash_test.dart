import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vitasense/app_scope.dart';
import 'package:vitasense/history/history_store.dart';
import 'package:vitasense/storage/app_storage.dart';
import 'package:vitasense/theme/splash_colors.dart';
import 'package:vitasense/ui/splash/splash_screen.dart';
import 'package:vitasense/ui/splash/startup.dart';

import 'support.dart';

final _splash = find.byType(SplashScreen);
final _dashboard = find.byKey(const Key('card-health'));

Future<AppServices> _services() => AppServices.create(
  store: MemoryStore(),
  profileStore: MemoryStore(),
  historyStore: MemoryHistoryStore(),
  deviceSourceFactory: (_) => FakeSource([sample()]),
);

/// Pumps the startup and renders the first frame of the animation.
Future<void> _start(WidgetTester tester, Future<AppServices> services) async {
  tester.view.physicalSize = const Size(420, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(Startup(services: services));
  await tester.pump();
}

/// P drawn, V drawn, wordmark opacity and slogan opacity.
(double, double, double, double) _stage(WidgetTester tester) {
  final painter =
      tester
              .widget<CustomPaint>(find.byKey(const Key('splash-monogram')))
              .painter!
          as SplashMonogramPainter;
  double opacity(String key) =>
      tester.widget<FadeTransition>(find.byKey(Key(key))).opacity.value;
  return (
    painter.p.value,
    painter.v.value,
    opacity('splash-wordmark'),
    opacity('splash-slogan'),
  );
}

final _partly = allOf(greaterThan(0), lessThan(1));

void main() {
  setUpAll(loadAppFont);

  testWidgets('the splash draws in sequence, then fades into the app', (
    tester,
  ) async {
    final services = await _services();
    await _start(tester, Future.value(services));
    expect(_stage(tester), (0, 0, 0, 0));
    expect(_dashboard, findsNothing);

    var elapsed = 0;
    Future<void> to(int milliseconds) async {
      await tester.pump(Duration(milliseconds: milliseconds - elapsed));
      elapsed = milliseconds;
    }

    await to(300);
    var (p, v, wordmark, slogan) = _stage(tester);
    expect(p, _partly);
    expect((v, wordmark, slogan), (0, 0, 0));

    await to(700);
    (p, v, wordmark, slogan) = _stage(tester);
    expect(p, 1);
    expect(v, _partly);
    expect((wordmark, slogan), (0, 0));

    await to(1050);
    (p, v, wordmark, slogan) = _stage(tester);
    expect((p, v), (1, 1));
    expect(wordmark, _partly);
    expect(slogan, 0);

    await to(1450);
    (p, v, wordmark, slogan) = _stage(tester);
    expect(wordmark, 1);
    expect(slogan, _partly);
    expect(_dashboard, findsNothing);

    await to(1700);
    expect(_stage(tester), (1, 1, 1, 1));
    expect(_dashboard, findsOneWidget);
    expect(_splash, findsOneWidget);

    await tester.pumpAndSettle();
    expect(_splash, findsNothing);
    expect(_dashboard, findsOneWidget);

    // Changing theme does not replay it.
    services.settings.setNight(false);
    await tester.pumpAndSettle();
    expect(_splash, findsNothing);
    await tester.tap(find.byKey(const Key('nav-settings')));
    await tester.pumpAndSettle();
    expect(_splash, findsNothing);
  });

  testWidgets('the splash waits for services that are still loading', (
    tester,
  ) async {
    final loading = Completer<AppServices>();
    await _start(tester, loading.future);
    await tester.pump(const Duration(seconds: 3));
    expect(_splash, findsOneWidget);
    expect(_dashboard, findsNothing);

    loading.complete(await _services());
    await tester.pumpAndSettle();
    expect(_splash, findsNothing);
    expect(_dashboard, findsOneWidget);
  });

  testWidgets('reduced motion skips the animation', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(
      tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
    );
    await _start(tester, Future.value(await _services()));
    // Well short of the 1650 ms the animation would take.
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(_splash, findsNothing);
    expect(_dashboard, findsOneWidget);
  });

  for (final brightness in Brightness.values) {
    testWidgets('the splash is burgundy with a $brightness system theme', (
      tester,
    ) async {
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      await _start(tester, Completer<AppServices>().future);
      final background = tester.widget<ColoredBox>(
        find.descendant(of: _splash, matching: find.byType(ColoredBox)).first,
      );
      expect(background.color, kSplashBackground);
      expect(tester.takeException(), isNull);
    });
  }
}
