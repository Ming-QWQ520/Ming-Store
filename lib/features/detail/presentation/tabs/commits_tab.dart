import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:prism_ui/prism_ui.dart';

import 'package:ming_store/app/router/route_paths.dart';
import 'package:ming_store/core/network/github_api.dart';
import 'package:ming_store/core/network/github_models.dart';
import 'package:ming_store/shared/utils/format_utils.dart';
import 'package:ming_store/features/detail/data/repo_list_providers.dart';
import 'package:ming_store/features/detail/l10n/detail_strings.dart';
import 'package:ming_store/features/detail/presentation/widgets/list_tiles.dart';
import 'package:ming_store/features/detail/presentation/widgets/paged_page.dart';

/// 提交 Tab：当前分支最近提交，点击查看提交详情。
class CommitsTab extends ConsumerWidget {
  const CommitsTab({
    super.key,
    required this.owner,
    required this.repo,
    required this.branch,
    required this.onViewAll,
  });

  final String owner;
  final String repo;
  final String branch;
  final VoidCallback onViewAll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = commitsProvider(owner, repo, branch);
    final commits = ref.watch(provider);
    return PagedBody<GitHubCommit>(
      controller: PrimaryScrollController.maybeOf(context),
      addTopPadding: false,
      state: commits,
      onRetry: () => ref.invalidate(provider),
      onLoadMore: () => ref.read(provider.notifier).loadMore(),
      emptyMessage: DetailStrings.noCommits,
      header: Align(
        alignment: AlignmentDirectional.centerEnd,
        child: TextButton(onPressed: onViewAll, child: Text(DetailStrings.viewAllCommits)),
      ),
      itemBuilder: (context, commit, index) => CommitTile(
        key: ValueKey<String>('commit-${commit.sha}'),
        commit: commit,
        onTap: () => context.push(RoutePaths.commitDetail(owner, repo, commit.sha)),
      ),
    );
  }
}

/// 议题 Tab：Open / Closed 数量与进入列表的入口。
class IssuesTab extends ConsumerWidget {
  const IssuesTab({
    super.key,
    required this.owner,
    required this.repo,
    required this.openIssuesCount,
    required this.onOpenList,
  });

  final String owner;
  final String repo;
  final int openIssuesCount;
  final VoidCallback onOpenList;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final opened = ref.watch(issueListProvider(owner, repo, IssueStateFilter.open, '', IssueSort.created));
    final closed = ref.watch(issueListProvider(owner, repo, IssueStateFilter.closed, '', IssueSort.created));
    return EntryListTab(
      entries: [
        EntrySummary(
          key: const ValueKey<String>('issues-open'),
          label: DetailStrings.openCount,
          count: _approxCount(opened),
          onTap: onOpenList,
        ),
        EntrySummary(
          key: const ValueKey<String>('issues-closed'),
          label: DetailStrings.closedCount,
          count: _approxCount(closed),
          onTap: onOpenList,
        ),
      ],
      actionLabel: DetailStrings.viewIssues,
      onAction: onOpenList,
      footnote: '${DetailStrings.issues} ${openIssuesCount}',
    );
  }
}

/// 拉取请求 Tab：Open / Closed 数量与进入列表的入口。
class PullsTab extends ConsumerWidget {
  const PullsTab({
    super.key,
    required this.owner,
    required this.repo,
    required this.onOpenList,
  });

  final String owner;
  final String repo;
  final VoidCallback onOpenList;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final opened = ref.watch(pullListProvider(owner, repo, IssueStateFilter.open, IssueSort.created));
    final closed = ref.watch(pullListProvider(owner, repo, IssueStateFilter.closed, IssueSort.created));
    return EntryListTab(
      entries: [
        EntrySummary(
          key: const ValueKey<String>('pulls-open'),
          label: DetailStrings.openPulls,
          count: _approxCount(opened),
          onTap: onOpenList,
        ),
        EntrySummary(
          key: const ValueKey<String>('pulls-closed'),
          label: DetailStrings.closedPulls,
          count: _approxCount(closed),
          onTap: onOpenList,
        ),
      ],
      actionLabel: DetailStrings.viewPulls,
      onAction: onOpenList,
    );
  }
}

/// 已加载条数；还有更多时加「+」表示仅为下限。
String _approxCount(AsyncValue<PagedState<Object?>> state) {
  final value = state.value;
  if (value == null) {
    return DetailStrings.loading;
  }
  return '${value.items.length}${value.hasMore ? '+' : ''}';
}

/// 入口摘要（标题 + 数量），点击跳转。
class EntrySummary {
  const EntrySummary({
    this.key,
    required this.label,
    required this.count,
    required this.onTap,
  });

  final Key? key;
  final String label;
  final String count;
  final VoidCallback onTap;
}

/// 「数量摘要 + 操作按钮」布局，议题 / 拉取请求 / 关注者 Tab 共用。
class EntryListTab extends StatelessWidget {
  const EntryListTab({
    super.key,
    required this.entries,
    required this.actionLabel,
    required this.onAction,
    this.footnote,
  });

  final List<EntrySummary> entries;
  final String actionLabel;
  final VoidCallback onAction;
  final String? footnote;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return CustomScrollView(
      controller: PrimaryScrollController.maybeOf(context),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          sliver: SliverList.builder(
            itemCount: entries.length,
            itemBuilder: (context, index) {
              final entry = entries[index];
              return Card(
                key: entry.key,
                onPressed: entry.onTap,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: ListRow(
                  padding: EdgeInsets.zero,
                  title: Text(entry.label),
                  trailing: Text(
                    entry.count,
                    style: AppTextStyle.title3.of(context).copyWith(color: colorScheme.primary),
                  ),
                ),
              );
            },
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 8,
              children: [
                FilledButton(onPressed: onAction, child: Text(actionLabel)),
                if (footnote != null)
                  Text(
                    footnote!,
                    style: AppTextStyle.footnote.of(context).copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
        ),
        SliverToBoxAdapter(child: SizedBox(height: context.bottomInset)),
      ],
    );
  }
}

/// 关注者 Tab：Star / Watchers 数量与 Star 用户列表入口。
class WatchersTab extends StatelessWidget {
  const WatchersTab({
    super.key,
    required this.stars,
    required this.watchers,
    required this.onViewStargazers,
  });

  final int stars;
  final int watchers;
  final VoidCallback onViewStargazers;

  @override
  Widget build(BuildContext context) {
    return EntryListTab(
      entries: [
        EntrySummary(
          key: const ValueKey<String>('watchers-stars'),
          label: DetailStrings.star,
          count: formatCount(stars),
          onTap: onViewStargazers,
        ),
        EntrySummary(
          key: const ValueKey<String>('watchers-watch'),
          label: DetailStrings.watchers,
          count: formatCount(watchers),
          onTap: onViewStargazers,
        ),
      ],
      actionLabel: DetailStrings.viewStargazers,
      onAction: onViewStargazers,
    );
  }
}
