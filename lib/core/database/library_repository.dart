import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:sqflite/sqflite.dart';

import 'package:ming_store/core/download/local_database_provider.dart';
import 'package:ming_store/core/database/app_database.dart';
import 'package:ming_store/core/database/library_models.dart';

part 'library_repository.g.dart';

/// 基于 sqflite 的 [LibraryRepository] 实现（表 `library_entries`）。
class SqfliteLibraryRepository implements LibraryRepository {
  SqfliteLibraryRepository({required this.database});

  /// 表名与任务 A 的 [AppDatabase] 保持一致。
  static const String table = AppDatabase.tableLibraryEntries;

  /// 数据库句柄的延迟获取：表在 AppDatabase.init() 之后才保证存在。
  final Future<Database> Function() database;

  @override
  Future<List<LibraryEntry>> getAll() async {
    final db = await database();
    final rows = await db.query(table, orderBy: 'downloaded_at DESC');
    return [for (final row in rows) LibraryEntry.fromMap(row)];
  }

  @override
  Future<LibraryEntry?> getById(String id) async {
    final db = await database();
    final rows = await db.query(table, where: 'id = ?', whereArgs: <Object?>[id]);
    return rows.isEmpty ? null : LibraryEntry.fromMap(rows.first);
  }

  @override
  Future<List<LibraryEntry>> getByRepo(String owner, String repo) async {
    final db = await database();
    final rows = await db.query(
      table,
      where: 'owner = ? AND repo = ?',
      whereArgs: <Object?>[owner, repo],
      orderBy: 'downloaded_at DESC',
    );
    return [for (final row in rows) LibraryEntry.fromMap(row)];
  }

  @override
  Future<void> upsert(LibraryEntry entry) async {
    final db = await database();
    await db.insert(
      table,
      entry.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<void> deleteById(String id) async {
    final db = await database();
    await db.delete(table, where: 'id = ?', whereArgs: <Object?>[id]);
  }

  @override
  Future<void> deleteByRepo(String owner, String repo) async {
    final db = await database();
    await db.delete(
      table,
      where: 'owner = ? AND repo = ?',
      whereArgs: <Object?>[owner, repo],
    );
  }

  @override
  Future<void> clear() async {
    final db = await database();
    await db.delete(table);
  }
}

/// Library 仓库（保活单例）。
@Riverpod(keepAlive: true)
LibraryRepository libraryRepository(Ref ref) {
  // 仓库方法在 build 结束之后才会被调用，因此用 read 延迟取数据库句柄
  return SqfliteLibraryRepository(
    database: () => ref.read(localDatabaseProvider.future),
  );
}

/// Library 全部条目；下载完成、删除后通过 `ref.invalidate(libraryEntriesProvider)` 刷新。
@riverpod
Future<List<LibraryEntry>> libraryEntries(Ref ref) {
  return ref.watch(libraryRepositoryProvider).getAll();
}
