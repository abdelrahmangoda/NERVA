import 'package:flutter/foundation.dart';

import '../history/history_repository.dart';
import '../storage/app_storage.dart';

const List<String> kNotificationChannels = ['Telegram', 'WhatsApp'];

/// Locally persisted user preferences.
class SettingsController extends ChangeNotifier {
  SettingsController(this._storage);

  final AppStorage _storage;

  bool _night = true;
  String _channel = kNotificationChannels.first;
  bool _messagePreview = true;
  int _retentionDays = kDefaultRetentionDays;
  int? _heartRateLow;
  int? _heartRateHigh;
  int? _spo2Low;

  bool get night => _night;
  String get channel => _channel;
  bool get messagePreview => _messagePreview;

  /// How long daily summaries and activity records are kept.
  int get retentionDays => _retentionDays;

  /// The user's own limits for listing readings. Null means not set; the app
  /// defines no medical thresholds of its own.
  int? get heartRateLow => _heartRateLow;
  int? get heartRateHigh => _heartRateHigh;
  int? get spo2Low => _spo2Low;

  Future<void> load() async {
    final saved = await _storage.readJson(AppStorage.settingsKey);
    if (saved is Map) {
      _apply(saved['night'], saved['channel'], saved['messagePreview']);
      final days = saved['retentionDays'];
      if (days is int && kRetentionChoices.contains(days)) {
        _retentionDays = days;
      }
      _heartRateLow = _whole(saved['heartRateLow']);
      _heartRateHigh = _whole(saved['heartRateHigh']);
      _spo2Low = _whole(saved['spo2Low']);
      return;
    }
    final appearance = await _storage.readJson(AppStorage.legacyAppearanceKey);
    final notifications = await _storage.readJson(
      AppStorage.legacyNotificationsKey,
    );
    final legacy = notifications is Map ? notifications : const {};
    _apply(appearance, legacy['channel'], legacy['enabled']);
  }

  void _apply(Object? night, Object? channel, Object? preview) {
    if (night is bool) _night = night;
    if (channel is String && kNotificationChannels.contains(channel)) {
      _channel = channel;
    }
    if (preview is bool) _messagePreview = preview;
  }

  void setNight(bool value) {
    if (_night == value) return;
    _night = value;
    _changed();
  }

  void setChannel(String value) {
    if (_channel == value || !kNotificationChannels.contains(value)) return;
    _channel = value;
    _changed();
  }

  void setMessagePreview(bool value) {
    if (_messagePreview == value) return;
    _messagePreview = value;
    _changed();
  }

  static int? _whole(Object? value) => value is int ? value : null;

  void setRetentionDays(int days) {
    if (_retentionDays == days || !kRetentionChoices.contains(days)) return;
    _retentionDays = days;
    _changed();
  }

  void setHeartRateLimits({int? low, int? high}) {
    _heartRateLow = low;
    _heartRateHigh = high;
    _changed();
  }

  void setSpo2Limit(int? low) {
    _spo2Low = low;
    _changed();
  }

  void _changed() {
    notifyListeners();
    _storage.writeJson(AppStorage.settingsKey, {
      'night': _night,
      'channel': _channel,
      'messagePreview': _messagePreview,
      'retentionDays': _retentionDays,
      'heartRateLow': ?_heartRateLow,
      'heartRateHigh': ?_heartRateHigh,
      'spo2Low': ?_spo2Low,
    });
  }
}
