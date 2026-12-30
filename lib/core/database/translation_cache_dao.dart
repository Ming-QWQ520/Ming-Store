import 'package:ming_store/core/database/app_database.dart';
import 'package:ming_store/core/database/storage_guard.dart';
import 'package:sqflite/sqflite.dart';

/// 翻译结果缓存（`translation_cache`）：键为原文哈希 + 目标语言 + 供应商/模型。
class TranslationCacheDao {
  TranslationCacheDao(this._appDatabase);

  final AppDatabase _appDatabase;

  Future<String?> get(String key) => guardStorage(() async {
    final db = await _appDatabase.database;
    final rows = await db.query(
      AppDatabase.tableTranslationCache,
      columns: const <String>['translated'],
      where: 'cache_key = ?',
      whereArgs: <Object?>[key],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['translated'] as String?;
  });

  /// 缓存永久保存：原文一旦变化就会生成新的键，旧条目不会被误用。
  Future<void> put(String key, String text) => guardStorage(() async {
    final db = await _appDatabase.database;
    await db.insert(
      AppDatabase.tableTranslationCache,
      <String, Object?>{
        'cache_key': key,
        'translated': text,
        'created_at': storageTimestamp(DateTime.now()),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  });
}
