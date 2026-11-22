import 'package:sqflite/sqflite.dart';

import '../../../../core/database/app_database.dart';
import '../../domain/entities/user_profile.dart';
import '../../domain/repositories/auth_repository.dart';

class LocalAuthRepository implements AuthRepository {
  LocalAuthRepository(this._database);

  static const _profileKey = 'current_profile_name';
  final AppDatabase _database;

  @override
  Future<UserProfile?> restoreSession() async {
    final db = await _database.database;
    final rows = await db.query(
      'settings',
      columns: ['value'],
      where: 'key = ?',
      whereArgs: [_profileKey],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return UserProfile(name: rows.first['value']! as String);
  }

  @override
  Future<UserProfile> signIn(String name) async {
    final normalizedName = name.trim();
    final db = await _database.database;
    await db.insert('settings', {
      'key': _profileKey,
      'value': normalizedName,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    return UserProfile(name: normalizedName);
  }

  @override
  Future<void> signOut() async {
    final db = await _database.database;
    await db.delete('settings', where: 'key = ?', whereArgs: [_profileKey]);
  }
}
