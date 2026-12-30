import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:ming_store/core/providers/settings_provider.dart';
import 'package:ming_store/core/translation/translation_models.dart';
import 'package:ming_store/core/translation/translation_provider.dart';

import 'package:ming_store/features/detail/data/repo_detail_providers.dart';

part 'readme_translation_provider.g.dart';

/// README 译文：读取原文后交给 [translationProvider]（带本地缓存与去重）。
///
/// 原文或翻译失败时抛出，由 UI 回退显示原文并提供重试。
///
/// 保活：译文按（原文、供应商、目标语言）缓存，原文 / 译文来回切换、
/// 切换 Tab 都不会重新请求翻译供应商。
@Riverpod(keepAlive: true)
Future<String> translatedReadme(Ref ref, String owner, String repo, String gitRef) async {
  final original = await ref.watch(repoReadmeProvider(owner, repo, gitRef).future);
  final providerId = ref.watch(activeTranslationProviderIdProvider);
  return ref.watch(
    translationProvider(
      TranslationRequest(text: original, providerId: providerId),
    ).future,
  );
}
