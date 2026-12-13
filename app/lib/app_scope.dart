import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'connection/monitor_controller.dart';
import 'emergency/emergency_controller.dart';
import 'emergency/notifier.dart';
import 'history/database_opener.dart';
import 'history/history_repository.dart';
import 'history/history_store.dart';
import 'history/sembast_history_store.dart';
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
    HistoryStore? historyStore,
    TelemetrySource Function(Uri endpoint)? deviceSourceFactory,
    EmergencyNotifier notifier = const UnconfiguredNotifier(),
  }) async {
    final storage = AppStorage(store ?? PreferencesStore());
    final settings = SettingsController(storage);
    await settings.load();
    final emergency = EmergencyController(storage: storage, notifier: notifier);
    await emergency.load();
    final database = historyStore ?? await _openHistoryStore();
    final history = HistoryRepository(
      store: database,
      retentionDays: settings.retentionDays,
    )..storageFailed = database == null;
    settings.addListener(() => history.retentionDays = settings.retentionDays);
    final monitor = MonitorController(
      storage: storage,
      history: history,
      deviceSourceFactory: deviceSourceFactory,
      onSample: emergency.observe,
      onSourceChanged: emergency.onSourceReset,
    );
    await monitor.load();
    return AppServices._(settings, monitor, emergency);
  }

  /// Null when the device cannot store history; monitoring still works.
  static Future<HistoryStore?> _openHistoryStore() async {
    try {
      final database = await openHistoryDatabase().timeout(
        const Duration(seconds: 10),
      );
      return SembastHistoryStore(database);
    } catch (error) {
      debugPrint('History database unavailable: $error');
      return null;
    }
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
