/// Persistence boundary for reading history. Records are plain JSON maps with
/// stable integer keys, so a later cloud sync can upload them as they are.
library;

typedef HistoryData = Map<String, Map<int, Map<String, Object?>>>;

/// One record to save, or to delete when [value] is null.
class HistoryWrite {
  const HistoryWrite(this.collection, this.key, this.value);

  final String collection;
  final int key;
  final Map<String, Object?>? value;
}

abstract class HistoryStore {
  static const List<String> collections = [
    'raw',
    'minute',
    'hour',
    'day',
    'activity',
    'meta',
  ];

  Future<HistoryData> load();

  /// Applies all writes together.
  Future<void> commit(List<HistoryWrite> writes);

  Future<void> clear();
}

/// Keeps records for the lifetime of the object. Used by tests.
class MemoryHistoryStore implements HistoryStore {
  final HistoryData data = {};
  int commits = 0;

  @override
  Future<HistoryData> load() async => {
    for (final entry in data.entries) entry.key: Map.of(entry.value),
  };

  @override
  Future<void> commit(List<HistoryWrite> writes) async {
    commits++;
    for (final write in writes) {
      final records = data.putIfAbsent(write.collection, () => {});
      final value = write.value;
      if (value == null) {
        records.remove(write.key);
      } else {
        records[write.key] = value;
      }
    }
  }

  @override
  Future<void> clear() async => data.clear();
}
