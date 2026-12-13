import 'package:flutter/widgets.dart';

import 'connection/monitor_controller.dart';
import 'emergency/emergency_controller.dart';
import 'emergency/notifier.dart';
import 'settings/settings_controller.dart';
import 'storage/app_storage.dart';
import 'telemetry/telemetry_source.dart';

/// Wires the layers together.
class AppServices {
  AppServices._(this.settings, this.monitor, this.emergency);

  final SettingsController settings;
  final MonitorController monitor;
  final EmergencyController emergency;

  static Future<AppServices> create({
    KeyValueStore? store,
    TelemetrySource Function(Uri endpoint)? deviceSourceFactory,
    EmergencyNotifier notifier = const UnconfiguredNotifier(),
  }) async {
    final storage = AppStorage(store ?? PreferencesStore());
    final settings = SettingsController(storage);
    await settings.load();
    final emergency = EmergencyController(storage: storage, notifier: notifier);
    await emergency.load();
    final monitor = MonitorController(
      storage: storage,
      deviceSourceFactory: deviceSourceFactory,
      onSample: emergency.observe,
      onSourceChanged: emergency.onSourceReset,
    );
    await monitor.load();
    return AppServices._(settings, monitor, emergency);
  }

  void dispose() {
    monitor.dispose();
    emergency.dispose();
    settings.dispose();
  }
}

class AppScope extends InheritedWidget {
  const AppScope({super.key, required this.services, required super.child});

  final AppServices services;

  static AppServices of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.services;

  @override
  bool updateShouldNotify(AppScope oldWidget) => services != oldWidget.services;
}
