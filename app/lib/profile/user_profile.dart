/// The Personal Profile. Missing answers stay null and "prefer not to say" is
/// an explicit value, so a future model can tell the two apart. The name is
/// identity only and is never part of the model features.
library;

enum Gender {
  male('Male'),
  female('Female');

  const Gender(this.label);
  final String label;
}

enum Smoking {
  never('Never smoked'),
  former('Former smoker'),
  current('Current smoker'),
  undisclosed('Prefer not to disclose');

  const Smoking(this.label);
  final String label;
}

enum Condition {
  diabetes('Diabetes'),
  hypertension('Hypertension'),
  cardiovascular('Cardiovascular disease'),
  asthma('Asthma'),
  otherRespiratory('Other respiratory condition'),
  epilepsy('Epilepsy'),
  anemia('Anemia'),
  otherChronic('Other chronic condition'),
  none('None'),
  undisclosed('Unknown or prefer not to disclose');

  const Condition(this.label);
  final String label;

  /// "None" and "Unknown" cannot be combined with anything else.
  bool get exclusive => this == none || this == undisclosed;
}

/// Unexplained fainting or sudden loss of consciousness.
enum Fainting {
  yes('Yes'),
  no('No'),
  notSure('Not sure');

  const Fainting(this.label);
  final String label;

  bool? get asBool => switch (this) {
    Fainting.yes => true,
    Fainting.no => false,
    Fainting.notSure => null,
  };
}

/// An answer to a yes-or-no question.
enum Answer {
  yes('Yes'),
  no('No'),
  undisclosed('Unknown or prefer not to disclose');

  const Answer(this.label);
  final String label;

  bool? get asBool => switch (this) {
    Answer.yes => true,
    Answer.no => false,
    Answer.undisclosed => null,
  };
}

enum BmiClass {
  underweight('Underweight'),
  healthy('Healthy weight'),
  overweight('Overweight'),
  obesity('Obesity');

  const BmiClass(this.label);
  final String label;
}

/// Adult categories are used from this age (CDC).
const int kAdultAge = 20;
const double kHealthyBmi = 18.5;
const double kOverweightBmi = 25;
const double kObesityBmi = 30;

/// Weight in kilograms over height in metres squared.
double? bmiOf(double? heightCm, double? weightKg) {
  if (heightCm == null || weightKg == null || heightCm <= 0) return null;
  final metres = heightCm / 100;
  return weightKg / (metres * metres);
}

/// Null below the adult age, or when the age is unknown: children and teens
/// need age- and sex-specific charts.
BmiClass? bmiClass(double? bmi, int? age) {
  if (bmi == null || age == null || age < kAdultAge) return null;
  // Classify the value as it is displayed, to one decimal place.
  final shown = (bmi * 10).round() / 10;
  if (shown < kHealthyBmi) return BmiClass.underweight;
  if (shown < kOverweightBmi) return BmiClass.healthy;
  if (shown < kObesityBmi) return BmiClass.overweight;
  return BmiClass.obesity;
}

int ageOn(DateTime birth, DateTime today) {
  var age = today.year - birth.year;
  if (today.month < birth.month ||
      (today.month == birth.month && today.day < birth.day)) {
    age--;
  }
  return age;
}

// Limits that catch typing mistakes. They are not medical ranges.
const double kMinHeightCm = 50, kMaxHeightCm = 250;
const double kMinWeightKg = 10, kMaxWeightKg = 350;
const int kMaxAge = 120;
const int kMaxNameLength = 80;
const int kMaxTextLength = 500;

bool validName(String name) {
  final text = name.trim();
  return text.length >= 2 && text.length <= kMaxNameLength;
}

bool validBirth(DateTime birth, DateTime today) {
  if (birth.isAfter(today)) return false;
  final age = ageOn(birth, today);
  return age >= 1 && age <= kMaxAge;
}

bool validHeight(double cm) => cm >= kMinHeightCm && cm <= kMaxHeightCm;

bool validWeight(double kg) => kg >= kMinWeightKg && kg <= kMaxWeightKg;

class UserProfile {
  const UserProfile({
    this.fullName,
    this.birth,
    this.gender,
    this.heightCm,
    this.weightKg,
    this.smoking,
    this.conditions = const {},
    this.fainting,
    this.faintingDetails,
    this.takesMedication,
    this.medications,
    this.notes,
    this.updatedAt,
    this.measuredAt,
  });

  static const empty = UserProfile();

  final String? fullName;
  final DateTime? birth;
  final Gender? gender;
  final double? heightCm;
  final double? weightKg;
  final Smoking? smoking;

  /// Empty means not answered yet.
  final Set<Condition> conditions;
  final Fainting? fainting;

  /// Optional, and only kept with a Yes.
  final String? faintingDetails;
  final Answer? takesMedication;
  final String? medications;
  final String? notes;
  final DateTime? updatedAt;

  /// When height or weight last changed, and so the BMI.
  final DateTime? measuredAt;

  double? get bmi => bmiOf(heightCm, weightKg);

  int? age(DateTime today) => birth == null ? null : ageOn(birth!, today);

  /// Every question the profile needs before a wearable can be connected.
  /// Notes, fainting details and the list of medicines are optional.
  List<(String, bool)> get required => [
    ('Full name', fullName != null),
    ('Date of birth', birth != null),
    ('Gender', gender != null),
    ('Height', heightCm != null),
    ('Weight', weightKg != null),
    ('Smoking', smoking != null),
    ('Chronic conditions', conditions.isNotEmpty),
    ('Unexplained fainting', fainting != null),
    ('Current medications', takesMedication != null),
  ];

  List<String> get missing => [
    for (final (label, done) in required)
      if (!done) label,
  ];

  bool get isComplete => missing.isEmpty;

  int get completion =>
      ((required.length - missing.length) * 100 / required.length).round();

  /// Inputs for a future model: no name and no date of birth. Unknown or
  /// undisclosed answers are null.
  Map<String, Object?> toFeatures(DateTime today) {
    final value = bmi;
    return {
      'ageYears': age(today),
      'gender': gender?.name,
      'heightCm': heightCm,
      'weightKg': weightKg,
      'bmi': value == null ? null : (value * 10).round() / 10,
      'smoking': smoking == Smoking.undisclosed ? null : smoking?.name,
      'conditions':
          conditions.isEmpty || conditions.contains(Condition.undisclosed)
          ? null
          : [
              for (final condition in Condition.values)
                if (condition != Condition.none &&
                    conditions.contains(condition))
                  condition.name,
            ],
      'unexplainedFainting': fainting?.asBool,
      'takesMedication': takesMedication?.asBool,
      'medications': takesMedication == Answer.yes ? medications : null,
      'profileCompletion': completion,
      'lastUpdated': updatedAt?.toIso8601String(),
    };
  }

  Map<String, Object?> toJson() => {
    'version': 1,
    'fullName': ?fullName,
    'birth': ?birth?.toIso8601String(),
    'gender': ?gender?.name,
    'heightCm': ?heightCm,
    'weightKg': ?weightKg,
    'smoking': ?smoking?.name,
    'conditions': [for (final condition in conditions) condition.name],
    // Not the old 'fainting' key: that answered a broader question.
    'unexplainedFainting': ?fainting?.name,
    'faintingDetails': ?faintingDetails,
    'takesMedication': ?takesMedication?.name,
    'medications': ?medications,
    'notes': ?notes,
    'updatedAt': ?updatedAt?.toIso8601String(),
    'measuredAt': ?measuredAt?.toIso8601String(),
  };

  /// Reads a stored profile, dropping anything that is not valid.
  static UserProfile fromJson(Object? json, DateTime today) {
    if (json is! Map) return empty;
    final Map<Object?, Object?> map = json;

    T? named<T extends Enum>(List<T> values, Object? name) {
      for (final value in values) {
        if (value.name == name) return value;
      }
      return null;
    }

    String? text(String key, int limit) {
      final value = map[key];
      if (value is! String || value.trim().isEmpty) return null;
      final trimmed = value.trim();
      return trimmed.length > limit ? trimmed.substring(0, limit) : trimmed;
    }

    DateTime? date(String key) {
      final value = map[key];
      return value is String ? DateTime.tryParse(value) : null;
    }

    double? number(String key, bool Function(double) valid) {
      final value = map[key];
      return value is num && valid(value.toDouble()) ? value.toDouble() : null;
    }

    final name = text('fullName', kMaxNameLength);
    final birth = date('birth');
    final conditions = map['conditions'];
    return UserProfile(
      fullName: name != null && validName(name) ? name : null,
      birth: birth != null && validBirth(birth, today) ? birth : null,
      gender: named(Gender.values, map['gender']),
      heightCm: number('heightCm', validHeight),
      weightKg: number('weightKg', validWeight),
      smoking: named(Smoking.values, map['smoking']),
      conditions: {
        if (conditions is List)
          for (final item in conditions) ?named(Condition.values, item),
      },
      fainting: named(Fainting.values, map['unexplainedFainting']),
      faintingDetails: map['unexplainedFainting'] == Fainting.yes.name
          ? text('faintingDetails', kMaxTextLength)
          : null,
      takesMedication: named(Answer.values, map['takesMedication']),
      medications: text('medications', kMaxTextLength),
      notes: text('notes', kMaxTextLength),
      updatedAt: date('updatedAt'),
      measuredAt: date('measuredAt'),
    );
  }
}
