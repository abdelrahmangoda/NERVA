import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;

import 'connection/monitor_controller.dart';
import 'emergency/emergency_controller.dart';
import 'emergency/notifier.dart';
import 'history/database_opener.dart';
import 'history/history_repository.dart';
import 'history/history_store.dart';
import 'history/sembast_history_store.dart';
import 'profile/profile_controller.dart';
import 'profile/secure_store.dart';
import 'settings/settings_controller.dart';
import 'storage/app_storage.dart';
import 'telemetry/telemetry_source.dart';

/// Wires the layers together.
class AppServices {
  AppServices._(this.settings, this.profile, this.monitor, this.emergency);

  final SettingsController settings;
  final ProfileController profile;
  final MonitorController monitor;
  final EmergencyController emergency;

  static Future<AppServices> create({
    KeyValueStore? store,
    KeyValueStore? profileStore,
    HistoryStore? historyStore,
    TelemetrySource Function(Uri endpoint)? deviceSourceFactory,
    EmergencyNotifier notifier = const UnconfiguredNotifier(),
  }) async {
    final storage = AppStorage(store ?? PreferencesStore());
    final settings = SettingsController(storage);
    final profile = ProfileController(profileStore ?? SecureStore());
    final emergency = EmergencyController(storage: storage, notifier: notifier);
    // Independent of each other, so they load together.
    final opening = historyStore == null
        ? _openHistoryStore()
        : Future<HistoryStore?>.value(historyStore);
    await Future.wait([settings.load(), profile.load(), emergency.load()]);
    final database = await opening;
    final history = HistoryRepository(
      store: database,
      retentionDays: settings.retentionDays,
    )..storageFailed = database == null;
    settings.addListener(() => history.retentionDays = settings.retentionDays);
    final monitor = MonitorController(
      storage: storage,
      history: history,
      deviceSourceFactory: deviceSourceFactory,
      canConnect: () => profile.isComplete,
      onSample: emergency.observe,
      onSourceChanged: emergency.onSourceReset,
    );
    await monitor.load();
    emergency.onSosChanged = (active) {
      if (!monitor.deviceSelected) return;
      final uri = Uri.parse(
        monitor.endpoint,
      ).resolve(active ? '/api/sos/on' : '/api/sos/off');
      unawaited(http.post(uri).catchError((_) => http.Response('', 500)));
    };
    return AppServices._(settings, profile, monitor, emergency);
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
    profile.dispose();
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
