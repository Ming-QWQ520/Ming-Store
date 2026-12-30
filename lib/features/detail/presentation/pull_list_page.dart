import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:ming_store/app/router/route_paths.dart';
import 'package:ming_store/core/network/github_api.dart';
import 'package:ming_store/core/network/github_models.dart';
import 'package:ming_store/features/detail/data/repo_list_providers.dart';
import 'package:ming_store/features/detail/l10n/detail_strings.dart';
import 'package:ming_store/features/detail/presentation/widgets/issue_filter_panel.dart';
import 'package:ming_store/features/detail/presentation/widgets/list_tiles.dart';
import 'package:ming_store/features/detail/presentation/widgets/paged_page.dart';

/// 拉取请求列表页：状态 / 排序筛选 + 分页。
class PullListPage extends ConsumerStatefulWidget {
  const PullListPage({super.key, required this.owner, required this.repo});

  final String owner;
  final String repo;

  @override
  ConsumerState<PullListPage> createState() => _PullListPageState();
}

class _PullListPageState extends ConsumerState<PullListPage> {
  IssueStateFilter _state = IssueStateFilter.open;
  IssueSort _sort = IssueSort.created;

  @override
  Widget build(BuildContext context) {
    final provider = pullListProvider(widget.owner, widget.repo, _state, _sort);
    return PagedPage<GitHubIssue>(
      title: DetailStrings.tabPulls,
      state: ref.watch(provider),
      onRetry: () => ref.invalidate(provider),
      onLoadMore: () => ref.read(provider.notifier).loadMore(),
      emptyMessage: DetailStrings.noPulls,
      header: IssueFilterPanel(
        state: _state,
        sort: _sort,
        onStateChanged: (state) => setState(() => _state = state),
        onSortChanged: (sort) => setState(() => _sort = sort),
      ),
      itemBuilder: (context, pull, index) => IssueTile(
        key: ValueKey<String>('pull-${pull.number}'),
        issue: pull,
        onTap: () =>
            context.push(RoutePaths.pullDetail(widget.owner, widget.repo, pull.number)),
      ),
    );
  }
}
