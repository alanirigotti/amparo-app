import 'dart:convert';
import 'dart:io';

import 'package:amparo/core/database/app_database.dart';
import 'package:amparo/features/auth/data/repositories/local_auth_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  late Directory temporary;
  late String filePath;
  late AppDatabase app;

  setUp(() async {
    temporary = await Directory.systemTemp.createTemp('amparo_migration_');
    filePath = '${temporary.path}/test.db';
    app = AppDatabase(
      databaseFactory: databaseFactoryFfi,
      databasePath: filePath,
    );
  });
  tearDown(() async {
    await app.close();
    await temporary.delete(recursive: true);
  });

  Future<List<String>> tables(Database db) async => [
    for (final row in await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table' "
      "AND name NOT LIKE 'sqlite_%' ORDER BY name",
    ))
      row['name']! as String,
  ];

  test('banco novo v4 guarda só o perfil, sem tabela de leituras', () async {
    final db = await app.database;
    expect(await db.getVersion(), 4);
    expect(await tables(db), ['settings']);
    final auth = LocalAuthRepository(app);
    await auth.signIn('Maria');
    await app.close();
    expect((await auth.restoreSession())?.name, 'Maria');
    await auth.signOut();
    expect(await auth.restoreSession(), isNull);
  });

  for (final oldVersion in [1, 2, 3]) {
    test(
      'migra v$oldVersion→v4 apagando o histórico e mantendo o perfil',
      () async {
        final old = await databaseFactoryFfi.openDatabase(
          filePath,
          options: OpenDatabaseOptions(
            version: oldVersion,
            onCreate: (db, _) async {
              // v1 schema; later versions only added nullable columns.
              await db.execute('''CREATE TABLE scan_history (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            raw_value TEXT NOT NULL, normalized_url TEXT,
            risk_level TEXT NOT NULL, score INTEGER NOT NULL,
            signals_json TEXT NOT NULL, scanned_at TEXT NOT NULL,
            was_opened INTEGER NOT NULL DEFAULT 0)''');
              await db.execute(
                'CREATE TABLE settings (key TEXT PRIMARY KEY, value TEXT NOT NULL)',
              );
            },
          ),
        );
        for (var id = 1; id <= 40; id++) {
          await old.insert('scan_history', {
            'id': id,
            'raw_value': 'https://example.com/?token=private-sentinel-$id',
            'normalized_url': 'https://example.com/?token=private-sentinel-$id',
            'risk_level': 'low',
            'score': 0,
            'signals_json': jsonEncode([]),
            'scanned_at': '2025-01-01T00:00:00.000',
            'was_opened': 1,
          });
        }
        await old.insert('settings', {
          'key': 'current_profile_name',
          'value': 'Ana',
        });
        await old.insert('settings', {
          'key': 'unrelated_setting',
          'value': 'preservar',
        });
        final settingsBefore = await old.query('settings', orderBy: 'key');
        await old.close();

        final migrated = await app.database;
        expect(await migrated.getVersion(), 4);
        expect(await tables(migrated), ['settings']);
        expect(
          await migrated.query('settings', orderBy: 'key'),
          settingsBefore,
        );
        expect((await LocalAuthRepository(app).restoreSession())?.name, 'Ana');
        await app.close();

        // VACUUM rewrote the file: the old links are not left in free pages.
        final bytes = await File(filePath).readAsBytes();
        expect(latin1.decode(bytes).contains('private-sentinel'), isFalse);

        final reopened = await app.database;
        expect(await reopened.getVersion(), 4);
        expect(await tables(reopened), ['settings']);
      },
    );
  }
}
