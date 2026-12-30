import 'dart:async';
import 'dart:developer' as developer;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ming_store/core/database/favorites_dao.dart';
import 'package:ming_store/core/providers/database_provider.dart';

/// 收藏持久化抽象：默认实现写入 `favorites` 表；测试可替换为内存实现。
abstract class FavoritesStore {
  Future<Set<String>> load();

  Future<void> add(String fullName);

  Future<void> remove(String fullName);
}

/// 基于任务 A 的 [FavoritesDao]（`favorites` 表，表结构见 CONTRACT.md）。
///
/// 卡片收藏时没有完整的仓库 JSON，这里只写入名称占位，离线展示由资料库页面负责补齐。
class DatabaseFavoritesStore implements FavoritesStore {
  DatabaseFavoritesStore(this._ref);

  final Ref _ref;

  FavoritesDao get _dao => FavoritesDao(_ref.read(appDatabaseProvider));

  @override
  Future<Set<String>> load() => _dao.all();

  @override
  Future<void> add(String fullName) async {
    final dao = _dao;
    if (await dao.has(fullName)) {
      return;
    }
    await dao.toggle(fullName, '{"fullName":"$fullName"}');
  }

  @override
  Future<void> remove(String fullName) => _dao.remove(fullName);
}

/// 收藏存储实现；测试中用 `favoritesStoreProvider.overrideWith((ref) => InMemoryFavoritesStore())` 替换。
final favoritesStoreProvider = Provider<FavoritesStore>(
  (ref) => DatabaseFavoritesStore(ref),
);

/// 收藏的仓库 `full_name` 集合（契约规定的固定形态）。
///
/// 先同步返回内存集合，再异步从数据库补齐，避免首帧空白；
/// 写库失败只记录日志，内存状态保持正确以便本次会话内继续使用。
class FavoritesNotifier extends Notifier<Set<String>> {
  Set<String> _favorites = <String>{};
  bool _loaded = false;

  @override
  Set<String> build() {
    if (!_loaded) {
      unawaited(_load());
    }
    return _favorites;
  }

  Future<void> _load() async {
    try {
      final stored = await ref.read(favoritesStoreProvider).load();
      _favorites = stored;
      _loaded = true;
      if (ref.mounted) {
        state = _favorites;
      }
    } on Object catch (error, stackTrace) {
      developer.log(
        '读取收藏失败',
        name: 'favorites',
        error: error,
        stackTrace: stackTrace,
      );
    }
  }

  /// 收藏 / 取消收藏（先更新内存状态，再持久化）。
  Future<void> toggle(String fullName) async {
    final next = Set<String>.of(state);
    final adding = !next.remove(fullName);
    if (adding) {
      next.add(fullName);
    }
    _favorites = next;
    state = next;
    try {
      final store = ref.read(favoritesStoreProvider);
      if (adding) {
        await store.add(fullName);
      } else {
        await store.remove(fullName);
      }
    } on Object catch (error, stackTrace) {
      developer.log(
        '写入收藏失败：$fullName',
        name: 'favorites',
        error: error,
        stackTrace: stackTrace,
      );
    }
  }

  bool isFavorite(String fullName) => state.contains(fullName);
}

/// 收藏 Provider（契约：`NotifierProvider<FavoritesNotifier, Set<String>>`）。
final favoritesProvider = NotifierProvider<FavoritesNotifier, Set<String>>(
  FavoritesNotifier.new,
);
