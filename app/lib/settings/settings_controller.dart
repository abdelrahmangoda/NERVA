import 'package:flutter/foundation.dart';

import '../storage/app_storage.dart';

const List<String> kNotificationChannels = ['Telegram', 'WhatsApp'];

/// Locally persisted user preferences.
class SettingsController extends ChangeNotifier {
  SettingsController(this._storage);

  final AppStorage _storage;

  bool _night = true;
  String _channel = kNotificationChannels.first;
  bool _messagePreview = true;

  bool get night => _night;
  String get channel => _channel;
  bool get messagePreview => _messagePreview;

  Future<void> load() async {
    final saved = await _storage.readJson(AppStorage.settingsKey);
    if (saved is Map) {
      _apply(saved['night'], saved['channel'], saved['messagePreview']);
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

  void _changed() {
    notifyListeners();
    _storage.writeJson(AppStorage.settingsKey, {
      'night': _night,
      'channel': _channel,
      'messagePreview': _messagePreview,
    });
  }
}
