import 'package:ming_store/core/database/app_database.dart';
import 'package:ming_store/core/database/storage_guard.dart';
import 'package:sqflite/sqflite.dart';

/// 浏览历史（`browse_history`），按最近访问时间倒序。
class BrowseHistoryDao {
  BrowseHistoryDao(this._appDatabase, {DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final AppDatabase _appDatabase;
  final DateTime Function() _now;

  /// 记录一次访问；同一仓库重复访问只刷新时间，不新增行。
  Future<void> record(String fullName) => guardStorage(() async {
    final db = await _appDatabase.database;
    await db.insert(
      AppDatabase.tableBrowseHistory,
      <String, Object?>{
        'full_name': fullName,
        'visited_at': storageTimestamp(_now()),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  });

  /// 最近访问过的仓库全名（新 → 旧）。
  Future<List<String>> recent({int limit = 50}) => guardStorage(() async {
    final db = await _appDatabase.database;
    final rows = await db.query(
      AppDatabase.tableBrowseHistory,
      columns: const <String>['full_name'],
      orderBy: 'visited_at DESC, id DESC',
      limit: limit < 0 ? 0 : limit,
    );
    return <String>[for (final row in rows) row['full_name']! as String];
  });

  Future<void> clear() => guardStorage(() async {
    final db = await _appDatabase.database;
    await db.delete(AppDatabase.tableBrowseHistory);
  });
}
