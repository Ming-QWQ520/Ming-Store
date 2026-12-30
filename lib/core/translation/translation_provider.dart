import 'package:flutter/foundation.dart';
import 'package:ming_store/core/database/translation_cache_dao.dart';
import 'package:ming_store/core/error/app_exception.dart';
import 'package:ming_store/core/providers/database_provider.dart';
import 'package:ming_store/core/translation/markdown_protector.dart';
import 'package:ming_store/core/translation/translation_models.dart';
import 'package:ming_store/core/translation/translation_providers_notifier.dart';
import 'package:ming_store/core/translation/translation_service_provider.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'translation_provider.g.dart';

/// 翻译失败的重试策略：只对网络抖动 / 超时重试两次。
///
/// Riverpod 3 默认会以指数退避重试任何异常十次；API Key 错误、响应格式错误这类
/// 问题重试也无法成功，只会让用户多等十几秒才看到失败提示。
Duration? translationRetry(int retryCount, Object error) {
  final transient =
      error is NetworkException || error is RequestTimeoutException;
  if (!transient || retryCount >= 2) return null;
  return Duration(seconds: 1 << retryCount);
}

/// 文本翻译：先查本地缓存，未命中才请求翻译供应商，并把结果写入缓存。
///
/// 同一 [TranslationRequest] 在 Riverpod 层面自动去重；切换原文 / 译文、
/// 重新进入页面都不会再次请求翻译供应商。
@Riverpod(retry: translationRetry)
Future<String> translation(Ref ref, TranslationRequest request) async {
  // 供应商列表是异步从磁盘加载的：必须等加载完成再选供应商，否则冷启动时会把
  // 用户已配置的供应商当成「未填写 API Key」的默认值，先闪一次翻译失败。
  await ref.read(translationProvidersProvider.notifier).ready;
  final config = _pickProvider(
    ref.watch(translationProvidersProvider),
    request.providerId,
  );
  if (config == null || !config.isConfigured) {
    throw TranslationException(
      userMessage: '请先在设置中填写翻译供应商的 API Key',
      providerId: request.providerId,
    );
  }
  final service = ref.watch(translationServiceProvider);
  final cache = TranslationCacheDao(ref.watch(appDatabaseProvider));
  if (request.text.trim().isEmpty) return request.text;

  final key = translationCacheKey(
    text: request.text,
    targetLanguage: request.targetLanguage,
    providerId: config.id,
    model: config.model,
  );
  final cached = await cache.get(key);
  if (cached != null) return cached;

  final protector = MarkdownProtector();
  final protected = protector.protect(request.text);
  final translated = await service.translate(
    provider: config,
    text: protected.text,
    targetLanguage: request.targetLanguage,
  );
  final restored = protector.restore(translated);
  await _store(cache, key, restored);
  return restored;
}

/// 请求中的供应商 ID 可能已被删除；此时回退到首个已配置的供应商，再退回到列表首项。
TranslationProviderConfig? _pickProvider(
  List<TranslationProviderConfig> providers,
  String requestedId,
) {
  for (final config in providers) {
    if (config.id == requestedId) return config;
  }
  for (final config in providers) {
    if (config.isConfigured) return config;
  }
  return providers.isEmpty ? null : providers.first;
}

/// 缓存写入失败（磁盘已满等）不应让已经拿到的译文丢失。
Future<void> _store(TranslationCacheDao cache, String key, String text) async {
  try {
    await cache.put(key, text);
  } on StorageException catch (e) {
    debugPrint('写入翻译缓存失败: $e');
  }
}
