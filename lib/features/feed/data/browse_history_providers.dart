import 'dart:async';
import 'dart:developer' as developer;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ming_store/core/database/browse_history_dao.dart';
import 'package:ming_store/core/providers/database_provider.dart';

/// 浏览历史写入抽象：默认写入 `browse_history` 表，测试可替换为内存实现。
abstract class BrowseHistoryStore {
  Future<void> record(String fullName);
}

/// 基于任务 A 的 [BrowseHistoryDao]：同一仓库重复访问只刷新时间。
class DatabaseBrowseHistoryStore implements BrowseHistoryStore {
  DatabaseBrowseHistoryStore(this._ref);

  final Ref _ref;

  @override
  Future<void> record(String fullName) {
    return BrowseHistoryDao(_ref.read(appDatabaseProvider)).record(fullName);
  }
}

/// 浏览历史存储；测试中用 `browseHistoryStoreProvider.overrideWith(...)` 替换。
final browseHistoryStoreProvider = Provider<BrowseHistoryStore>(
  (ref) => DatabaseBrowseHistoryStore(ref),
);

/// 记录浏览历史（详情页打开时调用）。
///
/// 历史记录属于附属功能：写入失败只记录日志，不影响页面展示。
void recordBrowse(WidgetRef ref, String fullName) {
  if (fullName.isEmpty) {
    return;
  }
  unawaited(_record(ref, fullName));
}

Future<void> _record(WidgetRef ref, String fullName) async {
  try {
    await ref.read(browseHistoryStoreProvider).record(fullName);
  } on Object catch (error, stackTrace) {
    developer.log(
      '写入浏览历史失败：$fullName',
      name: 'browse_history',
      error: error,
      stackTrace: stackTrace,
    );
  }
}
