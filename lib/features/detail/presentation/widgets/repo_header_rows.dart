import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart';

import 'package:ming_store/core/providers/settings_provider.dart';
import 'package:ming_store/core/translation/translation_models.dart';
import 'package:ming_store/core/translation/translation_provider.dart';
import 'package:ming_store/core/translation/translation_providers_notifier.dart';
import 'package:ming_store/features/detail/data/repo_detail_providers.dart';
import 'package:ming_store/features/detail/l10n/detail_strings.dart';

/// 简介行：译文可用时显示译文，并提供「原文 / 译文」切换。
class DescriptionRow extends StatelessWidget {
  const DescriptionRow({
    required this.description,
    required this.showOriginal,
    required this.onToggle,
  });

  final String description;
  final ValueListenable<bool> showOriginal;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    if (description.isEmpty) {
      return const SizedBox.shrink();
    }
    return Consumer(
      builder: (context, ref, _) {
        final colorScheme = Theme.of(context).colorScheme;
        final providerId = ref.watch(activeTranslationProviderIdProvider);
        final configured = ref.watch(autoTranslateProvider) &&
            ref.watch(translationProvidersProvider).any((config) => config.id == providerId && config.isConfigured);
        final translated = configured
            ? ref.watch(translationProvider(TranslationRequest(text: description, providerId: providerId)))
            : null;
        final translatedText = switch (translated) {
          AsyncData(:final value) => value,
          _ => null,
        };
        final canToggle = translatedText != null;
        return ValueListenableBuilder<bool>(
          valueListenable: showOriginal,
          builder: (context, showOriginal, _) {
            // 仅在译文可用时显示译文；此时 translatedText 已通过上方判空提升为非空。
            final showTranslation = canToggle && !showOriginal;
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    showTranslation ? translatedText : description,
                    key: Key(showTranslation ? 'detail-description-translated' : 'detail-description'),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyle.subheadline.of(context).copyWith(
                      color: translated?.isLoading == true && !showOriginal
                          ? colorScheme.onSurfaceVariant.withValues(alpha: 0.55)
                          : null,
                    ),
                  ),
                ),
                if (canToggle)
                  MinIconButtonTheme(
                    child: TextButton(
                      onPressed: onToggle,
                      child: Text(showOriginal ? DetailStrings.showTranslated : DetailStrings.showOriginal),
                    ),
                  ),
              ],
            );
          },
        );
      },
    );
  }
}

/// 默认分支 Chip → 点击弹出分支菜单。
class BranchSwitcher extends ConsumerWidget {
  const BranchSwitcher({required this.owner, required this.repoName, required this.branch});

  final String owner;
  final String repoName;
  final String branch;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final branches = ref.watch(branchesProvider(owner, repoName));
    return PopupAnchor(
      targetBuilder: (open) => Chip(
        key: const ValueKey<String>('branch-chip'),
        label: branch,
        selected: true,
        onPressed: open,
      ),
      popupBuilder: (_) => branches.when(
        data: (list) => PopupMenu(
          maxVisibleItems: 7,
          items: [
            for (final item in list)
              PopupMenuItem(
                label: item.name,
                checked: item.name == branch,
                onPressed: () => ref.read(repoBranchProvider(owner, repoName).notifier).setBranch(item.name),
              ),
          ],
        ),
        error: (_, _) => PopupMenu(
          items: [
            PopupMenuItem(
              label: DetailStrings.branchesFailed,
              onPressed: () => ref.invalidate(branchesProvider(owner, repoName)),
            ),
          ],
        ),
        loading: () => const PopupMenuLoading(),
      ),
    );
  }
}

/// 分支菜单加载中占位。
class PopupMenuLoading extends StatelessWidget {
  const PopupMenuLoading({super.key});

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.all(16),
      child: Center(child: ActivityIndicator()),
    );
  }
}
