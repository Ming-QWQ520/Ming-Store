import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart';

import 'package:ming_store/core/network/github_models.dart';
import 'package:ming_store/shared/utils/format_utils.dart';
import 'package:ming_store/shared/widgets/app_state_views.dart';
import 'package:ming_store/shared/widgets/external_link.dart';
import 'package:ming_store/features/detail/data/repo_list_providers.dart';
import 'package:ming_store/features/detail/l10n/detail_strings.dart';
import 'package:ming_store/features/detail/presentation/widgets/repo_scaffold.dart';

/// 贡献者 Tab：前 20 位头像网格 + 「查看更多」。
class ContributorsTab extends ConsumerWidget {
  const ContributorsTab({
    super.key,
    required this.owner,
    required this.repo,
    required this.onViewAll,
  });

  final String owner;
  final String repo;
  final VoidCallback onViewAll;

  /// 默认展示的贡献者数量（规范：前 20 位）。
  static const int previewCount = 20;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = contributorsProvider(owner, repo);
    final contributors = ref.watch(provider);
    final items = (contributors.value?.items ?? const <GitHubContributor>[])
        .take(previewCount)
        .toList(growable: false);
    return CustomScrollView(
      controller: PrimaryScrollController.maybeOf(context),
      slivers: [
        ...switch (contributors) {
          AsyncError(:final error) => [
            SliverFillRemaining(
              hasScrollBody: false,
              child: ErrorView(
                error: error,
                onRetry: () => ref.invalidate(provider),
              ),
            ),
          ],
          AsyncData(:final value) when value.isEmpty && !contributors.isLoading => [
            SliverFillRemaining(
              hasScrollBody: false,
              child: const EmptyView(message: DetailStrings.noContributors),
            ),
          ],
          AsyncData() => [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              sliver: SliverGrid.builder(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 4,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 8,
                  childAspectRatio: 0.85,
                ),
                itemCount: items.length,
                itemBuilder: (context, index) =>
                    ContributorCell(contributor: items[index]),
              ),
            ),
            SliverToBoxAdapter(
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                child: Padding(
                  padding: const EdgeInsets.only(top: 8, right: 16),
                  child: TextButton(onPressed: onViewAll, child: Text(DetailStrings.viewMoreContributors)),
                ),
              ),
            ),
          ],
          _ => [
            SliverFillRemaining(hasScrollBody: false, child: const LoadingView()),
          ],
        },
        SliverToBoxAdapter(child: SizedBox(height: context.bottomInset)),
      ],
    );
  }
}

/// 贡献者格子：头像、用户名、贡献数。
class ContributorCell extends StatelessWidget {
  const ContributorCell({super.key, required this.contributor, this.onTap});

  final GitHubContributor contributor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return PressRegion(
      onTap: onTap ?? () => openExternalLink(context, contributor.user.htmlUrl),
      shape: AppShape.sm,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            UserAvatar(url: contributor.user.avatarUrl, size: 56),
            const SizedBox(height: 8),
            Text(
              contributor.user.login,
              key: ValueKey<String>('contributor-${contributor.user.login}'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: AppTextStyle.footnote.of(context).copyWith(
                color: colorScheme.onSurface,
              ),
            ),
            Text(
              DetailStrings.contributionsOf(formatCount(contributor.contributions)),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: AppTextStyle.caption1.of(context).copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
