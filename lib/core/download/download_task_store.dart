import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import 'package:ming_store/core/database/app_database.dart';
import 'package:ming_store/core/download/download_models.dart';

/// 下载任务的持久化（表 `download_tasks(id, json)`，每行一条任务的 JSON）。
///
/// 任务在 App 重启后由此恢复；只持久化状态变化，进度变化不落库，避免高频写盘。
class DownloadTaskStore {
  const DownloadTaskStore({required this.database});

  /// 表名与任务 A 的 [AppDatabase] 保持一致。
  static const String table = AppDatabase.tableDownloadTasks;

  final Database database;

  /// 读取全部任务；单条 JSON 损坏时跳过该条并记录日志，不影响其他任务。
  Future<List<DownloadTaskInfo>> loadAll() async {
    final rows = await database.query(table, columns: ['id', 'json']);
    final tasks = <DownloadTaskInfo>[];
    for (final row in rows) {
      final raw = row['json'];
      if (raw is! String) continue;
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          tasks.add(DownloadTaskInfo.fromJson(Map<String, Object?>.from(decoded)));
        }
      } on FormatException catch (error) {
        debugPrint('忽略损坏的下载任务记录 ${row['id']}：$error');
      }
    }
    return tasks;
  }

  /// 写入或覆盖一条任务。
  Future<void> upsert(DownloadTaskInfo task) {
    return database.insert(
      table,
      <String, Object?>{'id': task.id, 'json': jsonEncode(task.toJson())},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// 批量写入任务。
  Future<void> upsertAll(Iterable<DownloadTaskInfo> tasks) {
    return Future.wait([for (final task in tasks) upsert(task)]);
  }

  /// 删除指定任务记录。
  Future<void> delete(Iterable<String> ids) async {
    final list = ids.toList(growable: false);
    if (list.isEmpty) return;
    final batch = database.batch();
    for (final id in list) {
      batch.delete(table, where: 'id = ?', whereArgs: <Object?>[id]);
    }
    await batch.commit(noResult: true);
  }
}
