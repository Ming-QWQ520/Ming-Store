import 'dart:convert';

import 'package:ming_store/core/database/app_database.dart';
import 'package:ming_store/core/database/storage_guard.dart';
import 'package:ming_store/core/translation/translation_models.dart';
import 'package:sqflite/sqflite.dart';

/// 翻译供应商配置（`translation_providers`），每行保存一份配置的 JSON。
class TranslationProvidersDao {
  TranslationProvidersDao(this._appDatabase);

  final AppDatabase _appDatabase;

  /// 按插入顺序返回全部供应商。
  Future<List<TranslationProviderConfig>> loadAll() => guardStorage(() async {
    final db = await _appDatabase.database;
    final rows = await db.query(
      AppDatabase.tableTranslationProviders,
      orderBy: 'rowid',
    );
    return <TranslationProviderConfig>[
      for (final row in rows)
        TranslationProviderConfig.fromJson(_decode(row['json'])),
    ];
  });

  /// 整体替换，保证磁盘内容与内存列表完全一致（含顺序）。
  Future<void> saveAll(List<TranslationProviderConfig> configs) =>
      guardStorage(() async {
        final db = await _appDatabase.database;
        await db.transaction((txn) async {
          await txn.delete(AppDatabase.tableTranslationProviders);
          for (final config in configs) {
            await txn.insert(
              AppDatabase.tableTranslationProviders,
              <String, Object?>{'id': config.id, 'json': _encode(config)},
            );
          }
        });
      });

  /// 新增或替换单个供应商。
  ///
  /// 不用 `INSERT OR REPLACE`：它会删除旧行再插入新行，rowid 随之改变，
  /// 而 [loadAll] 按 rowid 排序，编辑过的供应商重启后会跑到列表末尾。
  Future<void> upsert(TranslationProviderConfig config) => guardStorage(() async {
    final db = await _appDatabase.database;
    await db.transaction((txn) async {
      final updated = await txn.update(
        AppDatabase.tableTranslationProviders,
        <String, Object?>{'json': _encode(config)},
        where: 'id = ?',
        whereArgs: <Object?>[config.id],
      );
      if (updated == 0) {
        await txn.insert(
          AppDatabase.tableTranslationProviders,
          <String, Object?>{'id': config.id, 'json': _encode(config)},
        );
      }
    });
  });

  Future<void> delete(String id) => guardStorage(() async {
    final db = await _appDatabase.database;
    await db.delete(
      AppDatabase.tableTranslationProviders,
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
  });

  static String _encode(TranslationProviderConfig config) =>
      jsonEncode(config.toJson());

  static Map<String, Object?> _decode(Object? raw) {
    final decoded = jsonDecode(raw as String);
    if (decoded is! Map) {
      throw const FormatException('翻译供应商配置不是 JSON 对象');
    }
    return Map<String, Object?>.from(decoded);
  }
}
