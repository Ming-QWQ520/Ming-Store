import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:sqflite/sqflite.dart';

import 'package:ming_store/core/providers/database_provider.dart';

part 'local_database_provider.g.dart';

/// 下载任务与 Library 共用的数据库句柄。
///
/// 生产环境直接复用任务 A 的 [appDatabaseProvider]；单独抽一层 Provider 是为了让
/// 下载相关的测试可以注入内存数据库，而不必依赖 [AppDatabase] 的具体构造方式。
@Riverpod(keepAlive: true)
Future<Database> localDatabase(Ref ref) async {
  final appDatabase = ref.watch(appDatabaseProvider);
  await appDatabase.init();
  return appDatabase.database;
}
