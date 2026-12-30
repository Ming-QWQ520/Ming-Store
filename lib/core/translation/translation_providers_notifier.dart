import 'package:flutter/foundation.dart';
import 'package:ming_store/core/database/app_database.dart';
import 'package:ming_store/core/database/translation_providers_dao.dart';
import 'package:ming_store/core/error/app_exception.dart';
import 'package:ming_store/core/providers/database_provider.dart';
import 'package:ming_store/core/translation/translation_models.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'translation_providers_notifier.g.dart';

/// 翻译供应商列表（持久化到 `translation_providers` 表）。
///
/// [build] 必须同步返回初始值，因此先给出内置 DeepSeek，再异步用磁盘上的配置替换；
/// 修改类方法都会先等待 [ready]，避免在加载完成前写入导致旧数据被覆盖。
@Riverpod(keepAlive: true)
class TranslationProviders extends _$TranslationProviders {
  Future<void>? _ready;

  /// 持久化加载完成的 Future；加载失败不会抛出，而是保留默认供应商。
  Future<void> get ready => _ready ?? Future<void>.value();

  @override
  List<TranslationProviderConfig> build() {
    final loading = _load(TranslationProvidersDao(ref.watch(appDatabaseProvider)));
    _ready = loading;
    return <TranslationProviderConfig>[TranslationProviderConfig.deepSeek()];
  }

  Future<void> _load(TranslationProvidersDao dao) async {
    try {
      var configs = await dao.loadAll();
      if (configs.isEmpty) {
        configs = <TranslationProviderConfig>[TranslationProviderConfig.deepSeek()];
        await dao.saveAll(configs);
      }
      if (ref.mounted) state = configs;
    } on AppException catch (e) {
      // 读取失败时保留默认供应商，用户仍能进入设置页重新配置；日志不包含 API Key。
      debugPrint('读取翻译供应商配置失败: $e');
    }
  }

  /// 新增或更新供应商；ID 相同则整体替换。
  Future<void> upsert(TranslationProviderConfig config) async {
    await ready;
    if (!ref.mounted) return;
    await TranslationProvidersDao(ref.read(appDatabaseProvider)).upsert(config);
    if (!ref.mounted) return;
    final next = <TranslationProviderConfig>[...state];
    final index = next.indexWhere((item) => item.id == config.id);
    if (index < 0) {
      next.add(config);
    } else {
      next[index] = config;
    }
    state = next;
  }

  /// 删除供应商；至少保留一个，否则用户将无法再进入编辑页配置翻译。
  Future<void> remove(String id) async {
    await ready;
    if (!ref.mounted || state.length <= 1) return;
    await TranslationProvidersDao(ref.read(appDatabaseProvider)).delete(id);
    if (!ref.mounted) return;
    state = state.where((item) => item.id != id).toList(growable: false);
  }

  TranslationProviderConfig? byId(String id) {
    for (final config in state) {
      if (config.id == id) return config;
    }
    return null;
  }
}
