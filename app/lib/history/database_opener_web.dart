import 'package:sembast_web/sembast_web.dart';

/// Opens the history database in the browser's IndexedDB. Storage belongs to
/// the page address, including its port.
Future<Database> openHistoryDatabase() =>
    databaseFactoryWeb.openDatabase('vitasense_history');
