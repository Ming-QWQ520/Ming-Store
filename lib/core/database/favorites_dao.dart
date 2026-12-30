import 'package:ming_store/core/database/app_database.dart';
import 'package:ming_store/core/database/storage_guard.dart';
import 'package:sqflite/sqflite.dart';

/// 收藏仓库（`favorites`），以 `owner/repo` 为唯一键，并缓存仓库 JSON 供离线展示。
class FavoritesDao {
  FavoritesDao(this._appDatabase, {DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final AppDatabase _appDatabase;
  final DateTime Function() _now;

  /// 已收藏的仓库全名，按收藏顺序排列。
  Future<Set<String>> all() => guardStorage(() async {
    final db = await _appDatabase.database;
    final rows = await db.query(
      AppDatabase.tableFavorites,
      columns: const <String>['full_name'],
      orderBy: 'rowid',
    );
    return <String>{for (final row in rows) row['full_name']! as String};
  });

  Future<bool> has(String fullName) => guardStorage(() async {
    final db = await _appDatabase.database;
    final rows = await db.query(
      AppDatabase.tableFavorites,
      columns: const <String>['id'],
      where: 'full_name = ?',
      whereArgs: <Object?>[fullName],
      limit: 1,
    );
    return rows.isNotEmpty;
  });

  /// 切换收藏状态；判断与写入放在同一事务内，避免并发点击时出现重复行。
  Future<void> toggle(String fullName, String repoJson) => guardStorage(() async {
    final db = await _appDatabase.database;
    await db.transaction((txn) async {
      final existing = await txn.query(
        AppDatabase.tableFavorites,
        columns: const <String>['id'],
        where: 'full_name = ?',
        whereArgs: <Object?>[fullName],
        limit: 1,
      );
      if (existing.isNotEmpty) {
        await txn.delete(
          AppDatabase.tableFavorites,
          where: 'full_name = ?',
          whereArgs: <Object?>[fullName],
        );
        return;
      }
      await txn.insert(
        AppDatabase.tableFavorites,
        <String, Object?>{
          'full_name': fullName,
          'json': repoJson,
          'created_at': storageTimestamp(_now()),
        },
      );
    });
  });

  Future<void> remove(String fullName) => guardStorage(() async {
    final db = await _appDatabase.database;
    await db.delete(
      AppDatabase.tableFavorites,
      where: 'full_name = ?',
      whereArgs: <Object?>[fullName],
    );
  });
}
