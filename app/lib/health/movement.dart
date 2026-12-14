/// Groups the activity labels a wearable reports. The app classifies no motion
/// itself; an unknown label stays under "Other".
library;

enum MovementType {
  walking('Walking'),
  running('Running'),
  standing('Standing'),
  sitting('Sitting'),
  resting('Resting'),
  abnormal('Abnormal movement'),
  fall('Falls'),
  inactivity('Prolonged inactivity'),
  other('Other reported activity');

  const MovementType(this.label);
  final String label;

  /// Types worth listing among safety events.
  bool get safety => this == abnormal || this == fall || this == inactivity;

  static MovementType of(String activity) {
    final words = activity.toLowerCase().split(RegExp('[^a-z]+'));
    bool starts(List<String> stems) =>
        words.any((word) => stems.any(word.startsWith));

    if (starts(['fall', 'fell'])) return fall;
    if (starts(['inactiv', 'immobil'])) return inactivity;
    if (starts(['abnormal', 'unusual', 'irregular'])) return abnormal;
    if (starts(['run', 'jog'])) return running;
    if (starts(['walk', 'stair'])) return walking;
    if (starts(['stand'])) return standing;
    if (starts(['sit'])) return sitting;
    if (starts(['rest', 'lying', 'laying', 'sleep'])) return resting;
    return other;
  }
}
