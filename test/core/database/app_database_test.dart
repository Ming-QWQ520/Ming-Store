import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ming_store/core/database/app_database.dart';
import 'package:ming_store/core/database/browse_history_dao.dart';
import 'package:ming_store/core/database/favorites_dao.dart';
import 'package:ming_store/core/database/translation_cache_dao.dart';
import 'package:ming_store/core/database/translation_providers_dao.dart';
import 'package:ming_store/core/translation/translation_models.dart';
import 'package:sqflite_common_ffi/sqflite_common_ffi.dart';

void main() {
  late AppDatabase db;

  setUpAll(sqfliteFfiInit);

  setUp(() {
    databaseFactory = databaseFactoryFfi;
    db = AppDatabase.memory();
  });

  tearDown(() async {
    await db.close();
  });

  /// 应用自建的表名（按字母序）。
  ///
  /// `sqlite_sequence` 是 SQLite 在建表时为 `AUTOINCREMENT` 列自动创建的内部簿记表，
  /// 不属于应用契约，查询时排除；否则表数量会随是否使用自增列而变化。
  Future<List<String>> tableNames() async {
    final database = await db.database;
    final rows = await database.rawQuery(
      'SELECT name FROM sqlite_master '
      "WHERE type = 'table' AND name NOT LIKE 'sqlite_%' "
      'ORDER BY name',
    );
    return rows.map((row) => row['name']! as String).toList();
  }

  group('AppDatabase', () {
    test('init 创建全部契约表', () async {
      await db.init();
      expect(await tableNames(), <String>[
        'browse_history',
        'download_tasks',
        'favorites',
        'library_entries',
        'translation_cache',
        'translation_providers',
      ]);
      final database = await db.database;
      expect(await database.getVersion(), AppDatabase.schemaVersion);
    });

    test('init 可重复执行，database 懒打开且复用同一实例', () async {
      await db.init();
      await db.init();
      final database = await db.database;
      expect(identical(database, await db.database), isTrue);
      expect(await tableNames(), hasLength(6));
    });

    test('关闭后重新访问会得到全新的空库', () async {
      await db.init();
      await TranslationCacheDao(db).put('k', 'v');
      expect(await TranslationCacheDao(db).get('k'), 'v');
      await db.close();
      expect(await TranslationCacheDao(db).get('k'), isNull);
      expect(await tableNames(), hasLength(6));
    });

    test('并发访问 database 只打开一次', () async {
      final databases = await Future.wait<Database>([
        db.database,
        db.database,
        db.database,
      ]);
      expect(databases.toSet(), hasLength(1));
    });

    test('library_entries 与 download_tasks 可按契约列名读写', () async {
      await db.init();
      final database = await db.database;
      await database.insert(AppDatabase.tableLibraryEntries, <String, Object?>{
        'id': 'o__r__app.apk',
        'owner': 'o',
        'repo': 'r',
        'release_tag': 'v1',
        'file_name': 'app.apk',
        'local_path': '/tmp/app.apk',
        'size_bytes': 1024,
        'sha256': 'abc',
        'downloaded_at': '2026-01-01T00:00:00.000Z',
        'is_apk': 1,
        'source_url': 'https://github.com/o/r/releases/download/v1/app.apk',
      });
      await database.insert(AppDatabase.tableDownloadTasks, <String, Object?>{
        'id': 'task-1',
        'json': '{"status":"running"}',
      });
      final entry = (await database.query(AppDatabase.tableLibraryEntries)).single;
      expect(entry['owner'], 'o');
      expect(entry['is_apk'], 1);
      expect(entry['size_bytes'], 1024);
      final task = (await database.query(AppDatabase.tableDownloadTasks)).single;
      expect(task['json'], '{"status":"running"}');
    });

    test('file 构造使用磁盘文件', () async {
      final directory = await Directory.systemTemp.createTemp('ming_store_test');
      final path = '${directory.path}${Platform.pathSeparator}unit.db';
      final fileDb = AppDatabase.file(path);
      try {
        await fileDb.init();
        await TranslationCacheDao(fileDb).put('k', 'disk');
        expect(await TranslationCacheDao(fileDb).get('k'), 'disk');
        expect(await File(path).exists(), isTrue);
      } finally {
        await fileDb.close();
        await directory.delete(recursive: true);
      }
    });

    test('deferred 在首次打开时才解析路径', () async {
      var resolved = 0;
      final deferred = AppDatabase.deferred(() async {
        resolved++;
        return inMemoryDatabasePath;
      });
      expect(resolved, 0);
      await deferred.init();
      expect(resolved, 1);
      await deferred.close();
    });
  });

  group('TranslationCacheDao', () {
    test('未命中返回 null，put 后可读取且可覆盖', () async {
      await db.init();
      final dao = TranslationCacheDao(db);
      expect(await dao.get('missing'), isNull);
      await dao.put('k1', 'first');
      expect(await dao.get('k1'), 'first');
      await dao.put('k1', 'second');
      expect(await dao.get('k1'), 'second');
      final database = await db.database;
      final rows = await database.query(AppDatabase.tableTranslationCache);
      expect(rows, hasLength(1));
      expect(rows.single['created_at'], isNotEmpty);
    });
  });

  group('TranslationProvidersDao', () {
    const deepSeek = TranslationProviderConfig(
      id: 'deepseek',
      name: 'DeepSeek',
      baseUrl: 'https://api.deepseek.com/chat/completions',
      apiKey: '',
      model: 'deepseek-chat',
    );

    test('初始为空；saveAll 保持顺序并可整体替换', () async {
      await db.init();
      final dao = TranslationProvidersDao(db);
      expect(await dao.loadAll(), isEmpty);
      await dao.saveAll(<TranslationProviderConfig>[
        deepSeek,
        deepSeek.copyWith(id: 'b', name: 'B', apiKey: 'sk-b'),
      ]);
      final loaded = await dao.loadAll();
      expect(loaded.map((c) => c.id), <String>['deepseek', 'b']);
      expect(loaded[1].apiKey, 'sk-b');
      await dao.saveAll(<TranslationProviderConfig>[deepSeek]);
      expect((await dao.loadAll()).map((c) => c.id), <String>['deepseek']);
    });

    test('upsert 新增或替换，delete 删除', () async {
      await db.init();
      final dao = TranslationProvidersDao(db);
      await dao.upsert(deepSeek);
      await dao.upsert(deepSeek.copyWith(apiKey: 'sk-1'));
      expect((await dao.loadAll()).single.apiKey, 'sk-1');
      await dao.upsert(
        deepSeek.copyWith(
          id: 'custom',
          name: 'Custom',
          extraHeaders: <String, String>{'X-Custom': '1'},
          responsePath: 'data.text',
        ),
      );
      final loaded = await dao.loadAll();
      expect(loaded, hasLength(2));
      expect(loaded.last.extraHeaders['X-Custom'], '1');
      expect(loaded.last.responsePath, 'data.text');
      await dao.delete('deepseek');
      expect((await dao.loadAll()).map((c) => c.id), <String>['custom']);
    });

    test('upsert 更新已有供应商后顺序不变', () async {
      await db.init();
      final dao = TranslationProvidersDao(db);
      await dao.saveAll(<TranslationProviderConfig>[
        deepSeek,
        deepSeek.copyWith(id: 'b', name: 'B'),
        deepSeek.copyWith(id: 'c', name: 'C'),
      ]);
      await dao.upsert(deepSeek.copyWith(apiKey: 'sk-new'));
      await dao.upsert(deepSeek.copyWith(id: 'b', name: 'B', model: 'm2'));
      final loaded = await dao.loadAll();
      expect(loaded.map((c) => c.id), <String>['deepseek', 'b', 'c']);
      expect(loaded.first.apiKey, 'sk-new');
      expect(loaded[1].model, 'm2');
    });
  });

  group('FavoritesDao', () {
    test('toggle 添加与取消收藏', () async {
      await db.init();
      final dao = FavoritesDao(db);
      expect(await dao.all(), isEmpty);
      await dao.toggle('o/r', '{}');
      expect(await dao.all(), <String>{'o/r'});
      expect(await dao.has('o/r'), isTrue);
      await dao.toggle('o/r', '{}');
      expect(await dao.all(), isEmpty);
      expect(await dao.has('o/r'), isFalse);
    });

    test('remove 只删除指定仓库，收藏顺序按插入顺序', () async {
      await db.init();
      final dao = FavoritesDao(db);
      await dao.toggle('a/b', '{}');
      await dao.toggle('c/d', '{}');
      await dao.toggle('e/f', '{}');
      await dao.remove('c/d');
      expect(await dao.all(), <String>{'a/b', 'e/f'});
      expect((await dao.all()).toList(), <String>['a/b', 'e/f']);
    });
  });

  group('BrowseHistoryDao', () {
    test('record 刷新访问时间，recent 按时间倒序且受 limit 限制', () async {
      await db.init();
      var now = DateTime.utc(2026, 1, 1);
      final dao = BrowseHistoryDao(db, now: () => now);
      await dao.record('a/b');
      now = now.add(const Duration(minutes: 1));
      await dao.record('c/d');
      now = now.add(const Duration(minutes: 1));
      await dao.record('a/b');
      expect(await dao.recent(), <String>['a/b', 'c/d']);
      expect(await dao.recent(limit: 1), <String>['a/b']);
      final database = await db.database;
      expect(await database.query(AppDatabase.tableBrowseHistory), hasLength(2));
      await dao.clear();
      expect(await dao.recent(), isEmpty);
    });
  });
}
