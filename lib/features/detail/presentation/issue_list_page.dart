import 'dart:async';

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

/// 议题列表页：状态 / 标签 / 排序筛选 + 分页。
class IssueListPage extends ConsumerStatefulWidget {
  const IssueListPage({super.key, required this.owner, required this.repo});

  final String owner;
  final String repo;

  @override
  ConsumerState<IssueListPage> createState() => _IssueListPageState();
}

class _IssueListPageState extends ConsumerState<IssueListPage> {
  IssueStateFilter _state = IssueStateFilter.open;
  IssueSort _sort = IssueSort.created;
  String _labels = '';
  Timer? _labelsDebounce;

  @override
  void dispose() {
    _labelsDebounce?.cancel();
    super.dispose();
  }

  /// 标签输入防抖，避免每输入一个字符就请求一次。
  void _onLabelsChanged(String text) {
    _labelsDebounce?.cancel();
    _labelsDebounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) {
        setState(() => _labels = text.trim());
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = issueListProvider(widget.owner, widget.repo, _state, _labels, _sort);
    return PagedPage<GitHubIssue>(
      title: DetailStrings.tabIssues,
      state: ref.watch(provider),
      onRetry: () => ref.invalidate(provider),
      onLoadMore: () => ref.read(provider.notifier).loadMore(),
      emptyMessage: DetailStrings.noIssues,
      header: IssueFilterPanel(
        state: _state,
        sort: _sort,
        labels: _labels,
        onStateChanged: (state) => setState(() => _state = state),
        onSortChanged: (sort) => setState(() => _sort = sort),
        onLabelsChanged: _onLabelsChanged,
      ),
      itemBuilder: (context, issue, index) => IssueTile(
        key: ValueKey<String>('issue-${issue.number}'),
        issue: issue,
        onTap: () =>
            context.push(RoutePaths.issueDetail(widget.owner, widget.repo, issue.number)),
      ),
    );
  }
}
