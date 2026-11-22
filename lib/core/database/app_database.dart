import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart' as sqflite;

class AppDatabase {
  AppDatabase({sqflite.DatabaseFactory? databaseFactory, this.databasePath})
    : _databaseFactory = databaseFactory ?? sqflite.databaseFactory;

  final sqflite.DatabaseFactory _databaseFactory;
  final String? databasePath;
  sqflite.Database? _database;
  Future<sqflite.Database>? _opening;
  Future<void>? _closing;

  Future<sqflite.Database> get database async {
    if (_closing != null) await _closing;
    final current = _database;
    if (current != null) return current;
    final opening = _opening ??= _open();
    try {
      return await opening;
    } finally {
      if (identical(_opening, opening)) _opening = null;
    }
  }

  Future<sqflite.Database> _open() async {
    final filePath =
        databasePath ??
        path.join(await _databaseFactory.getDatabasesPath(), 'amparo.db');
    var historyDropped = false;
    final opened = await _databaseFactory.openDatabase(
      filePath,
      options: sqflite.OpenDatabaseOptions(
        version: schemaVersion,
        onCreate: (db, version) async {
          await db.execute('''
            CREATE TABLE settings (
              key TEXT PRIMARY KEY,
              value TEXT NOT NULL
            )
          ''');
        },
        // v4 removes the scan history (v1-v3). Readings are no longer stored,
        // so earlier profiles' links must not stay on the device. The profile
        // name in `settings` is kept.
        onUpgrade: (db, oldVersion, newVersion) async {
          if (oldVersion < 4) {
            await db.execute('DROP TABLE IF EXISTS scan_history');
            historyDropped = true;
          }
        },
        // VACUUM cannot run inside the upgrade transaction; it rewrites the
        // file so the dropped rows do not linger in free pages.
        onOpen: (db) async {
          if (historyDropped) await db.execute('VACUUM');
        },
      ),
    );
    _database = opened;
    return opened;
  }

  static const schemaVersion = 4;

  Future<void> close() async {
    final closing = _closing ??= _close();
    try {
      await closing;
    } finally {
      if (identical(_closing, closing)) _closing = null;
    }
  }

  Future<void> _close() async {
    final opening = _opening;
    if (opening != null) {
      try {
        await opening;
      } catch (_) {
        return;
      }
    }
    final current = _database;
    if (current == null) return;
    _database = null;
    await current.close();
  }
}
