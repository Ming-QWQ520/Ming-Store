import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:prism_ui/prism_ui.dart';

import 'package:ming_store/app/router/route_paths.dart';
import 'package:ming_store/core/network/github_models.dart';
import 'package:ming_store/features/detail/data/repo_list_providers.dart';
import 'package:ming_store/features/detail/l10n/detail_strings.dart';
import 'package:ming_store/features/detail/presentation/widgets/list_tiles.dart';
import 'package:ming_store/features/detail/presentation/widgets/paged_page.dart';

/// 某分支的全部提交（分页）。`ref` 来自路由 query，为空表示默认分支。
class CommitsPage extends ConsumerWidget {
  const CommitsPage({
    super.key,
    required this.owner,
    required this.repo,
    this.ref,
  });

  final String owner;
  final String repo;
  final String? ref;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = commitsProvider(owner, repo, this.ref ?? '');
    return PagedPage<GitHubCommit>(
      title: DetailStrings.commits,
      state: ref.watch(provider),
      onRetry: () => ref.invalidate(provider),
      onLoadMore: () => ref.read(provider.notifier).loadMore(),
      emptyMessage: DetailStrings.noCommits,
      header: (this.ref ?? '').isEmpty
          ? null
          : Builder(
              builder: (context) => Text(
                '${DetailStrings.branch}: ${this.ref}',
                style: AppTextStyle.footnote.of(context).copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
      itemBuilder: (context, commit, index) => CommitTile(
        key: ValueKey<String>('commit-${commit.sha}'),
        commit: commit,
        onTap: () => context.push(RoutePaths.commitDetail(owner, repo, commit.sha)),
      ),
    );
  }
}
