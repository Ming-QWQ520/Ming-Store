import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:ming_store/core/database/app_database.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'database_provider.g.dart';

/// 应用数据库（`ming_store.db`，位于应用文档目录）。
///
/// 数据库句柄在首次访问时才异步打开，因此这里不需要异步初始化即可同步返回实例；
/// 测试中通过 `appDatabaseProvider.overrideWith((ref) => AppDatabase.memory())` 替换。
@Riverpod(keepAlive: true)
AppDatabase appDatabase(Ref ref) {
  final database = AppDatabase.deferred(() async {
    final directory = await getApplicationDocumentsDirectory();
    return p.join(directory.path, AppDatabase.fileName);
  });
  ref.onDispose(database.close);
  return database;
}
