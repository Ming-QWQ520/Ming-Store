import 'dart:io';

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:ming_store/core/download/download_backend_provider.dart';
import 'package:ming_store/core/download/download_manager.dart';
import 'package:ming_store/core/download/download_storage.dart';
import 'package:ming_store/core/download/local_database_provider.dart';
import 'package:ming_store/core/providers/app_settings.dart';
import 'package:ming_store/core/providers/settings_provider.dart';
import 'package:sqflite_common_ffi/sqflite_common_ffi.dart';

import './fake_download_backend.dart';
import './fake_summary_notification_sink.dart';

/// 下载相关测试共用的环境：内存数据库 + 临时下载目录 + 伪后端 + 伪汇总通知。
class DownloadTestEnv {
  DownloadTestEnv._();

  static late Database database;
  static late Directory tempDir;
  static late FakeDownloadBackend backend;
  static late FakeSummaryNotificationSink summarySink;

  static const String createTasks = '''
CREATE TABLE IF NOT EXISTS download_tasks (
  id TEXT PRIMARY KEY,
  json TEXT NOT NULL
)''';

  static const String createLibrary = '''
CREATE TABLE IF NOT EXISTS library_entries (
  id TEXT PRIMARY KEY,
  owner TEXT,
  repo TEXT,
  release_tag TEXT,
  file_name TEXT,
  local_path TEXT,
  size_bytes INTEGER,
  sha256 TEXT,
  downloaded_at TEXT,
  is_apk INTEGER,
  source_url TEXT
)''';

  static Future<void> setUp() async {
    databaseFactory = databaseFactoryFfi;
    database = await openDatabase(inMemoryDatabasePath);
    await database.execute(createTasks);
    await database.execute(createLibrary);
    tempDir = await Directory.systemTemp.createTemp('ming_store_download_test');
    backend = FakeDownloadBackend();
    summarySink = FakeSummaryNotificationSink();
  }

  static Future<void> tearDown() async {
    backend.dispose();
    await database.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  }

  /// 下载相关的标准 Provider 覆盖；[databaseOverride] 用于替换默认的内存数据库句柄。
  static List<Override> overrides({
    bool useGhProxy = true,
    Override? databaseOverride,
  }) => [
    downloadBackendProvider.overrideWith((ref) => backend),
    // 真实实现会初始化 flutter_local_notifications，测试中一律替换为伪实现
    summaryNotificationSinkProvider.overrideWith((ref) => summarySink),
    databaseOverride ?? localDatabaseProvider.overrideWith((ref) async => database),
    downloadStorageProvider.overrideWith((ref) async => DownloadStorage(baseDirectory: tempDir.path)),
    settingsProvider.overrideWithBuild(
      (ref, _) => AppSettings.defaults().copyWith(useGhProxy: useGhProxy),
    ),
  ];

  /// 在临时下载目录下创建一个文件并返回其路径。
  static Future<String> createFile(String fileName, List<int> bytes) async {
    final file = File('${DownloadStorage(baseDirectory: tempDir.path).pathFor(fileName)}');
    await file.parent.create(recursive: true);
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }
}
