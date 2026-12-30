import 'package:sqflite/sqflite.dart';

/// 本地数据库（sqflite）：懒打开、版本 1、建表幂等。
///
/// 表名与列名是跨模块契约（下载 / Library / 收藏 / 浏览历史 / 翻译），其他模块会直接
/// 用 [database] 执行 SQL，因此全部以常量暴露，避免各自手写字符串出现拼写偏差。
class AppDatabase {
  /// 应用数据库文件（位于应用文档目录）。
  AppDatabase.file(String path, {DatabaseFactory? factory})
    : _pathResolver = (() => Future<String>.value(path)),
      _factory = factory;

  /// 内存库，用于单元测试；每次关闭后重新打开都会得到全新的空库。
  AppDatabase.memory({DatabaseFactory? factory})
    : _pathResolver = (() async => inMemoryDatabasePath),
      _factory = factory;

  /// 路径在首次打开时才异步解析。
  ///
  /// `path_provider` 只提供异步 API，而 Riverpod 的 Provider 需要同步返回实例，
  /// 因此把路径解析推迟到第一次访问数据库时。
  AppDatabase.deferred(
    Future<String> Function() pathResolver, {
    DatabaseFactory? factory,
  }) : _pathResolver = pathResolver,
       _factory = factory;

  static const int schemaVersion = 1;
  static const String fileName = 'ming_store.db';

  static const String tableLibraryEntries = 'library_entries';
  static const String tableDownloadTasks = 'download_tasks';
  static const String tableTranslationCache = 'translation_cache';
  static const String tableTranslationProviders = 'translation_providers';
  static const String tableBrowseHistory = 'browse_history';
  static const String tableFavorites = 'favorites';

  /// 全部建表语句；`IF NOT EXISTS` 保证 `init()` 与 `onCreate` 可以安全重复执行。
  static const List<String> createStatements = <String>[
    'CREATE TABLE IF NOT EXISTS library_entries ('
        'id TEXT PRIMARY KEY, '
        'owner TEXT, '
        'repo TEXT, '
        'release_tag TEXT, '
        'file_name TEXT, '
        'local_path TEXT, '
        'size_bytes INTEGER, '
        'sha256 TEXT, '
        'downloaded_at TEXT, '
        'is_apk INTEGER, '
        'source_url TEXT)',
    'CREATE TABLE IF NOT EXISTS download_tasks ('
        'id TEXT PRIMARY KEY, '
        'json TEXT)',
    'CREATE TABLE IF NOT EXISTS translation_cache ('
        'cache_key TEXT PRIMARY KEY, '
        'translated TEXT, '
        'created_at TEXT)',
    'CREATE TABLE IF NOT EXISTS translation_providers ('
        'id TEXT PRIMARY KEY, '
        'json TEXT)',
    'CREATE TABLE IF NOT EXISTS browse_history ('
        'id INTEGER PRIMARY KEY AUTOINCREMENT, '
        'full_name TEXT UNIQUE, '
        'visited_at TEXT)',
    'CREATE TABLE IF NOT EXISTS favorites ('
        'id INTEGER PRIMARY KEY AUTOINCREMENT, '
        'full_name TEXT UNIQUE, '
        'json TEXT, '
        'created_at TEXT)',
  ];

  final Future<String> Function() _pathResolver;
  final DatabaseFactory? _factory;

  Database? _database;
  Future<Database>? _opening;

  /// 懒打开的数据库实例；并发访问只会触发一次打开。
  Future<Database> get database {
    final opened = _database;
    if (opened != null && opened.isOpen) return Future<Database>.value(opened);
    return _opening ??= _open();
  }

  /// 打开数据库并确保全部表存在（应用启动时调用一次即可）。
  Future<void> init() async {
    await _createTables(await database);
  }

  /// 关闭数据库；之后再次访问 [database] 会重新打开。
  Future<void> close() async {
    final pending = _opening;
    final opened = _database;
    _opening = null;
    _database = null;
    if (opened != null) {
      await _closeIfOpen(opened);
      return;
    }
    if (pending == null) return;
    // 正在打开途中被关闭：等打开完成后再关，避免泄漏底层句柄。
    final Database? resolved = await pending.then<Database?>(
      (db) => db,
      onError: (Object _) => null,
    );
    if (resolved != null) await _closeIfOpen(resolved);
  }

  Future<Database> _open() async {
    try {
      final path = await _pathResolver();
      final factory = _factory ?? databaseFactory;
      final db = await factory.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: schemaVersion,
          onCreate: (db, _) => _createTables(db),
        ),
      );
      _database = db;
      return db;
    } finally {
      _opening = null;
    }
  }

  static Future<void> _createTables(Database db) async {
    for (final statement in createStatements) {
      await db.execute(statement);
    }
  }

  static Future<void> _closeIfOpen(Database db) async {
    if (db.isOpen) await db.close();
  }
}
