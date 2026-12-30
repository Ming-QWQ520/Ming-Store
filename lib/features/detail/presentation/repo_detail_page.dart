import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import 'package:ming_store/app/router/app_pages.dart';
import 'package:ming_store/app/router/route_paths.dart';
import 'package:ming_store/core/network/github_models.dart';
import 'package:ming_store/shared/widgets/app_state_views.dart';
import 'package:ming_store/features/feed/data/browse_history_providers.dart';
import 'package:ming_store/features/detail/data/repo_detail_providers.dart';
import 'package:ming_store/features/detail/l10n/detail_strings.dart';
import 'package:ming_store/features/detail/presentation/release_asset_picker.dart';
import 'package:ming_store/features/detail/presentation/tabs/actions_tab.dart';
import 'package:ming_store/features/detail/presentation/tabs/code_tab.dart';
import 'package:ming_store/features/detail/presentation/tabs/commits_tab.dart';
import 'package:ming_store/features/detail/presentation/tabs/contributors_tab.dart';
import 'package:ming_store/features/detail/presentation/tabs/readme_tab.dart';
import 'package:ming_store/features/detail/presentation/widgets/detail_tab_bar.dart';
import 'package:ming_store/features/detail/presentation/widgets/repo_header_delegate.dart';
import 'package:ming_store/features/detail/presentation/widgets/repo_scaffold.dart' show pageBar;

/// 项目详情页：可折叠头部（仓库主 / 全名 / 简介 / 标签 / 分支 / 统计）+ 8 个 Tab +
/// 底部固定的下载 / 更新操作区。
///
/// 各列表 Provider 均保活，Tab 切换与子页面往返不会重复请求。
class RepoDetailPage extends ConsumerStatefulWidget {
  const RepoDetailPage({
    super.key,
    required this.owner,
    required this.repo,
  });

  final String owner;
  final String repo;

  @override
  ConsumerState<RepoDetailPage> createState() => _RepoDetailPageState();
}

class _RepoDetailPageState extends ConsumerState<RepoDetailPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(
    length: DetailTab.values.length,
    vsync: this,
  );
  final ValueNotifier<bool> _showOriginalDescription = ValueNotifier<bool>(false);

  @override
  void initState() {
    super.initState();
    recordBrowse(ref, '${widget.owner}/${widget.repo}');
  }

  @override
  void dispose() {
    _tabs.dispose();
    _showOriginalDescription.dispose();
    super.dispose();
  }

  void _selectTab(DetailTab tab) {
    if (_tabs.index != tab.index) {
      _tabs.animateTo(tab.index);
    }
  }

  void _toggleDescription() {
    _showOriginalDescription.value = !_showOriginalDescription.value;
  }

  @override
  Widget build(BuildContext context) {
    final owner = widget.owner;
    final repo = widget.repo;
    final detail = ref.watch(repoDetailProvider(owner, repo));
    final branch = ref.watch(repoBranchProvider(owner, repo));
    return PrismScaffold(
      bar: pageBar(
        builder: (context) => AppBar(
          leading: IconButton(
            tooltip: DetailStrings.back,
            // 通过深链直接打开时没有上一页，此时回到首页而不是抛出 GoError。
            onPressed: () => popOrGoHome(context),
            icon: GlyphIcon(Glyphs.backFor(defaultTargetPlatform)),
          ),
          title: Text(
            '$owner/$repo',
            key: const ValueKey<String>('detail-title'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
      foot: DetailActionBar(owner: owner, repo: repo),
      footInset: DetailActionBar.height,
      body: detail.when(
        loading: () => const LoadingView(),
        error: (error, _) => ErrorView(
          error: error,
          onRetry: () => ref.invalidate(repoDetailProvider(owner, repo)),
        ),
        data: (repoDetail) => Builder(
          builder: (context) => NestedScrollView(
            headerSliverBuilder: (context, innerBoxIsScrolled) => [
              SliverPersistentHeader(
                pinned: true,
                delegate: RepoHeaderDelegate(
                  repo: repoDetail,
                  branch: branch,
                  barInset: context.appBarInset,
                  tabBar: DetailTabBar(controller: _tabs),
                  onStatTap: _selectTab,
                  showOriginalDescription: _showOriginalDescription,
                  onToggleDescription: _toggleDescription,
                ),
              ),
            ],
            body: TabBarView(
              controller: _tabs,
              children: [
                for (final tab in DetailTab.values)
                  _KeepAliveTab(
                    key: ValueKey<String>('detail-keepalive-${tab.name}'),
                    child: _buildTab(tab, repoDetail, branch),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTab(DetailTab tab, GitHubRepo repo, String branch) {
    final owner = widget.owner;
    final repoName = widget.repo;
    switch (tab) {
      case DetailTab.readme:
        return ReadmeTab(owner: owner, repo: repoName, branch: branch);
      case DetailTab.code:
        return CodeTab(owner: owner, repo: repoName, branch: branch);
      case DetailTab.commits:
        return CommitsTab(
          owner: owner,
          repo: repoName,
          branch: branch,
          onViewAll: () => context.push(
            '${RoutePaths.commits(owner, repoName)}?ref=${Uri.encodeQueryComponent(branch)}',
          ),
        );
      case DetailTab.issues:
        return IssuesTab(
          owner: owner,
          repo: repoName,
          openIssuesCount: repo.openIssuesCount,
          onOpenList: () => context.push(RoutePaths.issues(owner, repoName)),
        );
      case DetailTab.pulls:
        return PullsTab(
          owner: owner,
          repo: repoName,
          onOpenList: () => context.push(RoutePaths.pulls(owner, repoName)),
        );
      case DetailTab.actions:
        return ActionsTab(
          owner: owner,
          repo: repoName,
          onViewAll: () => context.push(RoutePaths.actions(owner, repoName)),
        );
      case DetailTab.contributors:
        return ContributorsTab(
          owner: owner,
          repo: repoName,
          onViewAll: () => context.push(RoutePaths.contributors(owner, repoName)),
        );
      case DetailTab.watchers:
        // 关注者 Tab 只依赖仓库统计与跳转回调，不需要 owner / repo。
        return WatchersTab(
          stars: repo.stargazersCount,
          watchers: repo.watchersCount,
          onViewStargazers: () =>
              context.push(RoutePaths.stargazers(owner, repoName)),
        );
    }
  }
}

/// 保活的 Tab 页面。
///
/// [TabBarView] 只保留视口附近的页面，切走的页面会被销毁重建，页面内的滚动位置
/// 与本地状态（原文 / 译文选择等）随之丢失。这里把访问过的页面保活：未访问过的
/// 页面仍然按需构建，访问过之后保留滚动位置与状态（各 Tab 的数据本身由保活的
/// Provider 缓存）。
class _KeepAliveTab extends StatefulWidget {
  const _KeepAliveTab({super.key, required this.child});

  final Widget child;

  @override
  State<_KeepAliveTab> createState() => _KeepAliveTabState();
}

class _KeepAliveTabState extends State<_KeepAliveTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
