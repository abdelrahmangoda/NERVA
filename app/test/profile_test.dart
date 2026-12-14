import 'package:flutter_test/flutter_test.dart';
import 'package:vitasense/connection/monitor_controller.dart';
import 'package:vitasense/history/history_repository.dart';
import 'package:vitasense/history/history_store.dart';
import 'package:vitasense/profile/profile_controller.dart';
import 'package:vitasense/profile/user_profile.dart';
import 'package:vitasense/storage/app_storage.dart';

import 'support.dart';

class _BrokenStore implements KeyValueStore {
  @override
  Future<String?> read(String key) async => throw StateError('locked');

  @override
  Future<void> write(String key, String value) async =>
      throw StateError('locked');

  @override
  Future<void> remove(String key) async {}
}

void main() {
  final today = DateTime(2026, 12, 14);

  test('BMI is weight over height in metres squared', () {
    expect(bmiOf(175, 70), closeTo(22.86, 0.01));
    expect(bmiOf(null, 70), isNull);
    expect(bmiOf(175, null), isNull);
    expect(bmiOf(0, 70), isNull);
  });

  test('adult categories apply only from age 20', () {
    expect(bmiClass(18.4, 30), BmiClass.underweight);
    expect(bmiClass(18.5, 30), BmiClass.healthy);
    expect(bmiClass(24.9, 30), BmiClass.healthy);
    expect(bmiClass(25, 30), BmiClass.overweight);
    expect(bmiClass(30, 30), BmiClass.obesity);
    // Classified as displayed.
    expect(bmiClass(24.96, 30), BmiClass.overweight);
    expect(bmiClass(22, 19), isNull);
    expect(bmiClass(22, null), isNull);
  });

  test('age counts whole years', () {
    expect(ageOn(DateTime(2000, 12, 14), today), 26);
    expect(ageOn(DateTime(2000, 12, 15), today), 25);
    expect(validBirth(DateTime(2027), today), isFalse);
    expect(validBirth(DateTime(1890), today), isFalse);
  });

  test('typing mistakes are rejected', () {
    expect(validName(' A '), isFalse);
    expect(validHeight(17.5), isFalse);
    expect(validHeight(175), isTrue);
    expect(validWeight(700), isFalse);
  });

  test('completion lists what is missing and notes stay optional', () {
    expect(UserProfile.empty.completion, 0);
    expect(UserProfile.empty.missing, hasLength(9));
    expect(UserProfile.empty.missing, isNot(contains('History of falls')));
    expect(completeProfile().isComplete, isTrue);
    expect(completeProfile().completion, 100);
    expect(completeProfile().notes, isNull);
  });

  test('stored invalid values are dropped', () {
    final profile = UserProfile.fromJson({
      'fullName': 'A',
      'heightCm': 9000,
      'weightKg': '70',
      'gender': 'unknown-value',
      'conditions': ['asthma', 'nonsense'],
    }, today);
    expect(profile.fullName, isNull);
    expect(profile.heightCm, isNull);
    expect(profile.weightKg, isNull);
    expect(profile.gender, isNull);
    expect(profile.conditions, {Condition.asthma});
  });

  test('model features carry no name or date of birth', () {
    final features = completeProfile().toFeatures(today);
    expect(features.keys, isNot(contains('fullName')));
    expect(features.keys, isNot(contains('birth')));
    expect(features.values, isNot(contains('Test Person')));
    expect(features['ageYears'], 36);
    expect(features['bmi'], 22.9);
    expect(features['gender'], 'female');
    // "Not sure" is unknown, not "no".
    expect(features['unexplainedFainting'], isNull);
    expect(features.keys, isNot(contains('historyOfFalls')));
    expect(features['conditions'], isEmpty);
    expect(UserProfile.empty.toFeatures(today)['conditions'], isNull);
  });

  test('gender is male or female, and nothing is assigned for the user', () {
    expect(Gender.values, [Gender.male, Gender.female]);
    for (final old in ['other', 'undisclosed', null]) {
      final profile = UserProfile.fromJson({
        ...completeProfile().toJson(),
        'gender': old,
      }, today);
      expect(profile.gender, isNull);
      expect(profile.missing, ['Gender']);
    }
  });

  test('answers to the replaced questions are not carried over', () {
    final old = completeProfile().toJson()
      ..remove('unexplainedFainting')
      ..['fainting'] = 'no'
      ..['falls'] = 'yes';
    final profile = UserProfile.fromJson(old, today);
    expect(profile.fainting, isNull);
    expect(profile.missing, ['Unexplained fainting']);
    expect(profile.toJson().keys, isNot(contains('falls')));
  });

  test('fainting details are optional and kept only with a Yes', () {
    final base = completeProfile().toJson();
    UserProfile read(String answer) => UserProfile.fromJson({
      ...base,
      'unexplainedFainting': answer,
      'faintingDetails': ' Twice this year ',
    }, today);

    expect(read('yes').faintingDetails, 'Twice this year');
    expect(read('yes').isComplete, isTrue);
    expect(read('no').faintingDetails, isNull);
    expect(read('notSure').faintingDetails, isNull);
  });

  test('the profile persists and dates the last measurement', () async {
    final store = MemoryStore();
    var now = DateTime(2026, 1, 1);
    final first = ProfileController(store, clock: () => now);
    expect(await first.save(completeProfile()), isTrue);

    final second = ProfileController(store, clock: () => now);
    await second.load();
    expect(second.isComplete, isTrue);
    expect(second.profile.measuredAt, DateTime(2026, 1, 1));

    now = DateTime(2026, 2, 1);
    await second.save(second.profile);
    expect(second.profile.measuredAt, DateTime(2026, 1, 1));
    expect(second.profile.updatedAt, DateTime(2026, 2, 1));
  });

  test('unavailable secure storage is reported, not hidden', () async {
    final controller = ProfileController(_BrokenStore());
    await controller.load();
    expect(controller.storageFailed, isTrue);
    expect(await controller.save(completeProfile()), isFalse);
    // Kept for this session.
    expect(controller.isComplete, isTrue);
  });

  test('the connection gate blocks new and resumed connections', () async {
    var allowed = false;
    final store = MemoryStore();
    MonitorController controller() {
      final monitor = MonitorController(
        storage: AppStorage(store),
        history: HistoryRepository(store: MemoryHistoryStore()),
        deviceSourceFactory: (_) => FakeSource([sample()]),
        canConnect: () => allowed,
      );
      addTearDown(monitor.dispose);
      return monitor;
    }

    final blocked = controller();
    expect(blocked.connect('192.168.4.1'), kProfileRequired);
    expect(blocked.mode, MonitorMode.idle);

    allowed = true;
    expect(controller().connect('192.168.4.1'), isNull);
    await Future<void>.delayed(Duration.zero);

    allowed = false;
    final resumed = controller();
    await resumed.load();
    expect(resumed.mode, MonitorMode.idle);
  });
}
