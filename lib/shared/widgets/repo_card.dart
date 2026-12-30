import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import 'package:ming_store/app/theme/app_glyphs.dart';
import 'package:ming_store/core/network/github_models.dart';
import 'package:ming_store/core/providers/settings_provider.dart';
import 'package:ming_store/core/translation/translation_models.dart';
import 'package:ming_store/core/translation/translation_provider.dart';
import 'package:ming_store/core/translation/translation_providers_notifier.dart';
import 'package:ming_store/features/feed/data/favorites_providers.dart';
import 'package:ming_store/features/feed/l10n/feed_strings.dart';
import 'package:ming_store/features/feed/presentation/language_colors.dart';
import 'package:ming_store/shared/utils/format_utils.dart';
import 'package:ming_store/shared/widgets/gh_image.dart';

/// 仓库卡片：名称、中文描述、Star、语言、更新时间、收藏按钮、topics。
///
/// 描述在开启自动翻译且当前供应商已配置时请求译文；翻译中显示灰色原文，
/// 失败或未配置时显示原文，保证卡片始终可读。
class RepoCard extends StatelessWidget {
  const RepoCard({
    super.key,
    required this.repo,
    this.onTap,
    this.badge,
  });

  final GitHubRepo repo;

  /// 点击整卡。
  final VoidCallback? onTap;

  /// 右上角附加标记（已下载 / 可更新）。
  final Widget? badge;

  @override
  Widget build(BuildContext context) {
    return Consumer(
      builder: (context, ref, _) {
        final colorScheme = Theme.of(context).colorScheme;
        final isFavorite = ref.watch(
          favoritesProvider.select((set) => set.contains(repo.fullName)),
        );
        final caption = AppTextStyle.footnote.of(context).copyWith(
          color: colorScheme.onSurfaceVariant,
        );
        final topics = repo.topics.take(3).toList(growable: false);
        final badge = this.badge;
        return Card(
          onPressed: onTap,
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [
              Row(
                spacing: 12,
                children: [
                  RepoAvatar(url: repo.avatarUrl),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 2,
                      children: [
                        Text(
                          repo.fullName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyle.headline.of(context, emphasized: true),
                        ),
                        Text(
                          repo.ownerLogin,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: caption,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    key: ValueKey<String>('favorite-${repo.fullName}'),
                    tooltip: isFavorite
                        ? FeedStrings.unfavorite
                        : FeedStrings.favorite,
                    isSelected: isFavorite,
                    onPressed: () => unawaited(
                      ref.read(favoritesProvider.notifier).toggle(repo.fullName),
                    ),
                    icon: const GlyphIcon(AppGlyphs.star),
                    selectedIcon: const GlyphIcon(AppGlyphs.star, fill: 1),
                  ),
                ],
              ),
              ?badge,
              _DescriptionText(description: repo.description),
              if (topics.isNotEmpty)
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final topic in topics) Chip(label: topic),
                  ],
                ),
              Wrap(
                spacing: 12,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    '${FeedStrings.starLabel} ${formatCount(repo.stargazersCount)}',
                    key: ValueKey<String>('stars-${repo.id}'),
                    style: caption,
                  ),
                  if (repo.language.isNotEmpty)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 4,
                      children: [
                        LanguageDot(language: repo.language),
                        Text(repo.language, style: caption),
                      ],
                    ),
                  Text(
                    '${FeedStrings.updatedPrefix} '
                    '${formatRelativeTime(repo.pushedAt ?? repo.updatedAt)}',
                    style: caption,
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

/// 仓库描述：按设置决定显示译文还是原文。
class _DescriptionText extends ConsumerWidget {
  const _DescriptionText({required this.description});

  final String description;

  static bool _providerConfigured(WidgetRef ref, String providerId) => ref
      .watch(translationProvidersProvider)
      .any((config) => config.id == providerId && config.isConfigured);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (description.isEmpty) {
      return const SizedBox.shrink();
    }
    final original = Text(
      description,
      key: const Key('repo-description'),
      maxLines: 3,
      overflow: TextOverflow.ellipsis,
    );
    final autoTranslate = ref.watch(autoTranslateProvider);
    final providerId = ref.watch(activeTranslationProviderIdProvider);
    if (!autoTranslate || !_providerConfigured(ref, providerId)) {
      return original;
    }
    final translated = ref.watch(
      translationProvider(TranslationRequest(text: description, providerId: providerId)),
    );
    return translated.when(
      data: (text) => Text(
        text,
        key: const Key('repo-description-translated'),
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
      ),
      error: (_, _) => original,
      loading: () => Text(
        description,
        key: const Key('repo-description-loading'),
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
        style: DefaultTextStyle.of(context).style.copyWith(
          color: Theme.of(context).colorScheme.onSurfaceVariant.withValues(alpha: 0.55),
        ),
      ),
    );
  }
}

/// 仓库头像：地址为空时显示占位圆点，避免发起无效图片请求。
class RepoAvatar extends StatelessWidget {
  const RepoAvatar({super.key, required this.url, this.size = 40});

  final String url;
  final double size;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(size / 2);
    if (url.isEmpty) {
      return DecoratedBox(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          shape: BoxShape.circle,
        ),
        child: SizedBox.square(dimension: size),
      );
    }
    return GhImage(url: url, width: size, height: size, borderRadius: radius);
  }
}
