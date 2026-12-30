import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart';

import 'package:ming_store/core/error/app_exception.dart';
import 'package:ming_store/core/providers/settings_provider.dart';
import 'package:ming_store/core/translation/translation_providers_notifier.dart';
import 'package:ming_store/shared/widgets/app_state_views.dart';
import 'package:ming_store/shared/widgets/markdown_view.dart';
import 'package:ming_store/features/detail/data/readme_translation_provider.dart';
import 'package:ming_store/features/detail/data/repo_detail_providers.dart';
import 'package:ming_store/features/detail/l10n/detail_strings.dart';

/// README Tab：原文 / 译文切换（默认按设置），翻译由 `translatedReadmeProvider` 缓存，
/// 来回切换不会重复翻译。
class ReadmeTab extends ConsumerWidget {
  const ReadmeTab({
    super.key,
    required this.owner,
    required this.repo,
    required this.branch,
  });

  final String owner;
  final String repo;
  final String branch;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final original = ref.watch(repoReadmeProvider(owner, repo, branch));
    final mode = ref.watch(readmeViewModeProvider(owner, repo));
    final providerId = ref.watch(activeTranslationProviderIdProvider);
    final configured = ref.watch(autoTranslateProvider) &&
        ref.watch(translationProvidersProvider).any(
          (config) => config.id == providerId && config.isConfigured,
        );
    final wantTranslation = mode == ReadmeTextMode.translated && configured;
    final translated = wantTranslation
        ? ref.watch(translatedReadmeProvider(owner, repo, branch))
        : null;
    return CustomScrollView(
      controller: PrimaryScrollController.maybeOf(context),
      slivers: [
        SliverToBoxAdapter(
          child: ReadmeToolbar(
            mode: configured ? mode : ReadmeTextMode.original,
            translating: translated?.isLoading ?? false,
            onModeChanged: (mode) =>
                ref.read(readmeViewModeProvider(owner, repo).notifier).set(mode),
          ),
        ),
        ..._slivers(
          context,
          ref,
          original,
          translated,
          wantTranslation: wantTranslation,
          showNotConfiguredNotice: mode == ReadmeTextMode.translated && !configured,
        ),
        SliverToBoxAdapter(child: SizedBox(height: context.bottomInset)),
      ],
    );
  }

  List<Widget> _slivers(
    BuildContext context,
    WidgetRef ref,
    AsyncValue<String> original,
    AsyncValue<String>? translated, {
    required bool wantTranslation,
    required bool showNotConfiguredNotice,
  }) {
    if (original.hasError) {
      final error = original.error;
      if (error is ServerException && error.statusCode == 404) {
        return [
          SliverFillRemaining(
            hasScrollBody: false,
            child: const EmptyView(message: DetailStrings.readmeMissing),
          ),
        ];
      }
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: ErrorView(
            error: error!,
            onRetry: () => ref.invalidate(repoReadmeProvider(owner, repo, branch)),
          ),
        ),
      ];
    }
    final originalText = original.value;
    if (originalText == null) {
      return [
        SliverFillRemaining(hasScrollBody: false, child: const LoadingView()),
      ];
    }
    if (!wantTranslation || translated == null) {
      return [
        if (showNotConfiguredNotice)
          const SliverToBoxAdapter(
            child: _Notice(text: DetailStrings.translationNotConfigured),
          ),
        SliverToBoxAdapter(
          key: const ValueKey<String>('readme-original'),
          child: MarkdownView(
            data: originalText,
            owner: owner,
            repo: repo,
            ref: branch,
          ),
        ),
      ];
    }
    return switch (translated) {
      AsyncData(:final value) => [
        SliverToBoxAdapter(
          key: const ValueKey<String>('readme-translated'),
          child: MarkdownView(
            data: value,
            owner: owner,
            repo: repo,
            ref: branch,
          ),
        ),
      ],
      AsyncError() => [
        SliverToBoxAdapter(child: _Notice(text: DetailStrings.translateFailed, onRetry: () => ref.invalidate(translatedReadmeProvider(owner, repo, branch)))),
        SliverToBoxAdapter(
          key: const ValueKey<String>('readme-original'),
          child: MarkdownView(
            data: originalText,
            owner: owner,
            repo: repo,
            ref: branch,
          ),
        ),
      ],
      _ => [
        SliverToBoxAdapter(
          key: const ValueKey<String>('readme-original'),
          child: MarkdownView(
            data: originalText,
            owner: owner,
            repo: repo,
            ref: branch,
          ),
        ),
      ],
    };
  }
}

/// 顶部工具条：原文 / 译文切换与翻译状态。
class ReadmeToolbar extends StatelessWidget {
  const ReadmeToolbar({
    super.key,
    required this.mode,
    required this.translating,
    required this.onModeChanged,
  });

  final ReadmeTextMode mode;
  final bool translating;
  final ValueChanged<ReadmeTextMode> onModeChanged;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          Row(
            children: [
              SizedBox(
                width: 180,
                child: SegmentedControl<ReadmeTextMode>(
                  segments: const [
                    (ReadmeTextMode.translated, DetailStrings.showTranslated),
                    (ReadmeTextMode.original, DetailStrings.showOriginal),
                  ],
                  value: mode,
                  onChanged: onModeChanged,
                ),
              ),
              const Spacer(),
              if (translating) ...[
                const ActivityIndicator(size: 18),
                const SizedBox(width: 8),
                Text(
                  DetailStrings.translating,
                  style: AppTextStyle.footnote.of(context).copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
          if (translating) const LinearProgressIndicator(minHeight: 2),
        ],
      ),
    );
  }
}

/// 提示条（翻译失败 / 未配置供应商），可选重试按钮。
class _Notice extends StatelessWidget {
  const _Notice({required this.text, this.onRetry});

  final String text;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              key: ValueKey<String>('notice-$text'),
              style: AppTextStyle.footnote.of(context).copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          if (onRetry != null)
            TextButton(onPressed: onRetry, child: Text(DetailStrings.retry)),
        ],
      ),
    );
  }
}
