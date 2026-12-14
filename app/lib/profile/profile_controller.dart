import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../storage/app_storage.dart';
import 'user_profile.dart';

const String kProfileKey = 'predivit.profile';

/// Holds the profile and keeps it in encrypted storage. Nothing here is sent
/// anywhere, and no value is ever written to a log.
class ProfileController extends ChangeNotifier {
  ProfileController(this._store, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final KeyValueStore _store;
  final DateTime Function() _clock;

  UserProfile _profile = UserProfile.empty;
  bool _storageFailed = false;

  UserProfile get profile => _profile;
  bool get isComplete => _profile.isComplete;

  /// The secure storage could not be read or written.
  bool get storageFailed => _storageFailed;

  Future<void> load() async {
    try {
      final raw = await _store.read(kProfileKey);
      if (raw != null) {
        _profile = UserProfile.fromJson(jsonDecode(raw), _clock());
      }
    } catch (_) {
      // The error could quote the stored text, so it is not logged.
      _storageFailed = true;
      debugPrint('The profile could not be read.');
    }
  }

  /// Saves [next]. Returns false when it could only be kept until the app
  /// closes.
  Future<bool> save(UserProfile next) async {
    final now = _clock();
    final measured =
        next.heightCm != _profile.heightCm ||
        next.weightKg != _profile.weightKg;
    final json = next.toJson()
      ..['updatedAt'] = now.toIso8601String()
      ..remove('measuredAt');
    final measuredAt = measured ? now : _profile.measuredAt;
    if (measuredAt != null) json['measuredAt'] = measuredAt.toIso8601String();
    _profile = UserProfile.fromJson(json, now);
    notifyListeners();
    try {
      await _store.write(kProfileKey, jsonEncode(json));
      _storageFailed = false;
    } catch (_) {
      _storageFailed = true;
      debugPrint('The profile could not be saved.');
    }
    return !_storageFailed;
  }
}
