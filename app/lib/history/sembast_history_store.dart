import 'package:sembast/sembast.dart';

import 'history_store.dart';

/// History in a local Sembast database: a file on Android, IndexedDB on web.
class SembastHistoryStore implements HistoryStore {
  SembastHistoryStore(this._database);

  final Database _database;

  StoreRef<int, Map<String, Object?>> _store(String name) =>
      intMapStoreFactory.store(name);

  @override
  Future<HistoryData> load() async {
    final data = <String, Map<int, Map<String, Object?>>>{};
    for (final name in HistoryStore.collections) {
      final records = await _store(name).find(_database);
      data[name] = {for (final record in records) record.key: record.value};
    }
    return data;
  }

  @override
  Future<void> commit(List<HistoryWrite> writes) =>
      _database.transaction((transaction) async {
        for (final write in writes) {
          final record = _store(write.collection).record(write.key);
          final value = write.value;
          if (value == null) {
            await record.delete(transaction);
          } else {
            await record.put(transaction, value);
          }
        }
      });

  @override
  Future<void> clear() => _database.transaction((transaction) async {
    for (final name in HistoryStore.collections) {
      await _store(name).delete(transaction);
    }
  });
}
