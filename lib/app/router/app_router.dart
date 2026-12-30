import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:ming_store/features/detail/presentation/action_run_detail_page.dart';
import 'package:ming_store/features/detail/presentation/actions_page.dart';
import 'package:ming_store/features/detail/presentation/code_browser_page.dart';
import 'package:ming_store/features/detail/presentation/commit_detail_page.dart';
import 'package:ming_store/features/detail/presentation/commits_page.dart';
import 'package:ming_store/features/detail/presentation/contributors_page.dart';
import 'package:ming_store/features/detail/presentation/file_viewer_page.dart';
import 'package:ming_store/features/detail/presentation/issue_detail_page.dart';
import 'package:ming_store/features/detail/presentation/issue_list_page.dart';
import 'package:ming_store/features/detail/presentation/pull_detail_page.dart';
import 'package:ming_store/features/detail/presentation/pull_list_page.dart';
import 'package:ming_store/features/detail/presentation/repo_detail_page.dart';
import 'package:ming_store/features/detail/presentation/stargazers_page.dart';
import 'package:ming_store/features/downloads/presentation/downloads_page.dart';
import 'package:ming_store/features/feed/presentation/feed_page.dart';
import 'package:ming_store/features/library/presentation/library_page.dart';
import 'package:ming_store/features/search/presentation/search_page.dart';
import 'package:ming_store/features/settings/presentation/settings_page.dart';
import 'package:ming_store/features/settings/presentation/translation_provider_edit_page.dart';
import 'package:ming_store/features/settings/presentation/translation_providers_page.dart';
import 'package:ming_store/app/widgets/app_shell.dart';
import 'package:ming_store/app/widgets/route_error_page.dart';
import 'package:ming_store/app/router/app_pages.dart';
import 'package:ming_store/app/router/route_paths.dart';

/// 全局路由：底部导航 Shell（5 个分支，各自保持状态）+ 全屏子路由 + 错误页。
final routerProvider = Provider<GoRouter>((ref) {
  final router = buildAppRouter();
  ref.onDispose(router.dispose);
  return router;
});

/// 把契约中的绝对模式（`/repo/:owner/:repo/issues/:number`）转成
/// 挂在 `/repo/:owner/:repo` 下的相对子路径（`issues/:number`）。
String repoChildPattern(String absolutePattern) =>
    absolutePattern.substring('${RoutePaths.repoPattern}/'.length);

/// go_router 18 已不支持 `:path*` 通配符，这里改用等价的正则约束 `:path(.*)`，
/// 使文件路径中的斜杠也能被单个参数捕获。
String wildcardChildPattern(String absolutePattern) =>
    repoChildPattern(absolutePattern).replaceFirst(':path*', r':path(.*)');

/// 读取整数路径参数；非法时返回 null。
int? intPathParameter(GoRouterState state, String name) =>
    int.tryParse(state.pathParameters[name] ?? '');

/// 路由守卫：根路径与非法参数重定向到安全位置，其余放行。
///
/// - `/` → 首页；
/// - owner / repo 为空 → 首页；
/// - `number` 不是整数 → 对应的议题 / 拉取请求列表页；
/// - `runId` 不是整数 → 操作列表页。
FutureOr<String?> redirectAppRoute(BuildContext context, GoRouterState state) {
  if (state.uri.path == '/') return RoutePaths.feed;

  final params = state.pathParameters;
  final owner = params['owner'];
  final repo = params['repo'];
  final inRepo = params.containsKey('owner') || params.containsKey('repo');
  if (inRepo && (owner == null || owner.isEmpty || repo == null || repo.isEmpty)) {
    return RoutePaths.feed;
  }
  if (params.containsKey('number') && intPathParameter(state, 'number') == null) {
    // `number` 同时出现在议题与拉取请求的详情路径中，按路径区分要退回的列表页。
    final isPull = state.uri.path.contains('/pulls/');
    return isPull
        ? RoutePaths.pulls(owner!, repo!)
        : RoutePaths.issues(owner!, repo!);
  }
  if (params.containsKey('runId') && intPathParameter(state, 'runId') == null) {
    return RoutePaths.actions(owner!, repo!);
  }
  return null;
}

/// 底部导航的 5 个分支。
List<StatefulShellBranch> _branches() => <StatefulShellBranch>[
  _branch(RoutePaths.feed, RouteNames.feed, () => const FeedPage()),
  _branch(RoutePaths.search, RouteNames.search, () => const SearchPage()),
  _branch(RoutePaths.downloads, RouteNames.downloads, () => const DownloadsPage()),
  _branch(RoutePaths.library, RouteNames.library, () => const LibraryPage()),
  _branch(RoutePaths.settings, RouteNames.settings, () => const SettingsPage()),
];

StatefulShellBranch _branch(
  String path,
  String name,
  Widget Function() page,
) => StatefulShellBranch(
  routes: <RouteBase>[
    GoRoute(
      path: path,
      name: name,
      pageBuilder: (context, state) => branchPage(state, page()),
    ),
  ],
);

/// `/repo/:owner/:repo` 下的全部子页面。
List<RouteBase> _repoChildren() => <RouteBase>[
  GoRoute(
    path: repoChildPattern(RoutePaths.issuesPattern),
    name: RouteNames.issueList,
    pageBuilder: (context, state) =>
        cardPage(state, _repoPage(state, IssueListPage.new)),
  ),
  GoRoute(
    path: repoChildPattern(RoutePaths.issueDetailPattern),
    name: RouteNames.issueDetail,
    pageBuilder: (context, state) => _intPage(
      state,
      'number',
      RoutePaths.issues,
      (owner, repo, number) =>
          IssueDetailPage(owner: owner, repo: repo, number: number),
    ),
  ),
  GoRoute(
    path: repoChildPattern(RoutePaths.pullsPattern),
    name: RouteNames.pullList,
    pageBuilder: (context, state) =>
        cardPage(state, _repoPage(state, PullListPage.new)),
  ),
  GoRoute(
    path: repoChildPattern(RoutePaths.pullDetailPattern),
    name: RouteNames.pullDetail,
    pageBuilder: (context, state) => _intPage(
      state,
      'number',
      RoutePaths.pulls,
      (owner, repo, number) =>
          PullDetailPage(owner: owner, repo: repo, number: number),
    ),
  ),
  GoRoute(
    path: repoChildPattern(RoutePaths.actionsPattern),
    name: RouteNames.actions,
    pageBuilder: (context, state) =>
        cardPage(state, _repoPage(state, ActionsPage.new)),
  ),
  GoRoute(
    path: repoChildPattern(RoutePaths.actionRunDetailPattern),
    name: RouteNames.actionRunDetail,
    pageBuilder: (context, state) => _intPage(
      state,
      'runId',
      RoutePaths.actions,
      (owner, repo, runId) =>
          ActionRunDetailPage(owner: owner, repo: repo, runId: runId),
    ),
  ),
  GoRoute(
    path: repoChildPattern(RoutePaths.contributorsPattern),
    name: RouteNames.contributors,
    pageBuilder: (context, state) =>
        cardPage(state, _repoPage(state, ContributorsPage.new)),
  ),
  GoRoute(
    path: repoChildPattern(RoutePaths.stargazersPattern),
    name: RouteNames.stargazers,
    pageBuilder: (context, state) =>
        cardPage(state, _repoPage(state, StargazersPage.new)),
  ),
  GoRoute(
    path: repoChildPattern(RoutePaths.commitsPattern),
    name: RouteNames.commits,
    pageBuilder: (context, state) => cardPage(
      state,
      CommitsPage(
        owner: state.pathParameters['owner'] ?? '',
        repo: state.pathParameters['repo'] ?? '',
        ref: state.uri.queryParameters['ref'],
      ),
    ),
  ),
  GoRoute(
    path: repoChildPattern(RoutePaths.commitDetailPattern),
    name: RouteNames.commitDetail,
    pageBuilder: (context, state) => cardPage(
      state,
      CommitDetailPage(
        owner: state.pathParameters['owner'] ?? '',
        repo: state.pathParameters['repo'] ?? '',
        sha: state.pathParameters['sha'] ?? '',
      ),
    ),
  ),
  // 代码浏览：仓库根目录（无路径）与任意深度路径各一条路由。
  GoRoute(
    path: repoChildPattern(RoutePaths.treePattern).replaceFirst('/:path*', ''),
    pageBuilder: (context, state) => cardPage(
      state,
      CodeBrowserPage(
        owner: state.pathParameters['owner'] ?? '',
        repo: state.pathParameters['repo'] ?? '',
        ref: state.uri.queryParameters['ref'],
      ),
    ),
  ),
  GoRoute(
    path: wildcardChildPattern(RoutePaths.treePattern),
    name: RouteNames.tree,
    pageBuilder: (context, state) => cardPage(
      state,
      CodeBrowserPage(
        owner: state.pathParameters['owner'] ?? '',
        repo: state.pathParameters['repo'] ?? '',
        path: state.pathParameters['path'] ?? '',
        ref: state.uri.queryParameters['ref'],
      ),
    ),
  ),
  GoRoute(
    path: wildcardChildPattern(RoutePaths.blobPattern),
    name: RouteNames.blob,
    pageBuilder: (context, state) => cardPage(
      state,
      FileViewerPage(
        owner: state.pathParameters['owner'] ?? '',
        repo: state.pathParameters['repo'] ?? '',
        path: state.pathParameters['path'] ?? '',
        ref: state.uri.queryParameters['ref'],
      ),
    ),
  ),
];

GoRouter buildAppRouter() => GoRouter(
  initialLocation: RoutePaths.feed,
  redirect: redirectAppRoute,
  errorBuilder: buildRouteErrorPage,
  routes: <RouteBase>[
    StatefulShellRoute.indexedStack(
      pageBuilder: (context, state, navigationShell) => ShellPage(
        key: state.pageKey,
        name: state.name,
        child: AppShell(navigationShell: navigationShell),
      ),
      branches: _branches(),
    ),
    GoRoute(
      path: RoutePaths.repoPattern,
      name: RouteNames.repo,
      pageBuilder: (context, state) =>
          cardPage(state, _repoPage(state, RepoDetailPage.new)),
      routes: _repoChildren(),
    ),
    GoRoute(
      path: RoutePaths.translationProviders,
      name: RouteNames.translationProviders,
      pageBuilder: (context, state) =>
          cardPage(state, const TranslationProvidersPage()),
    ),
    GoRoute(
      path: RoutePaths.translationProviderEdit,
      name: RouteNames.translationProviderEdit,
      pageBuilder: (context, state) => cardPage(
        state,
        TranslationProviderEditPage(
          providerId: state.uri.queryParameters['providerId'],
        ),
      ),
    ),
  ],
);

/// 只需要 owner / repo 的页面。
Widget _repoPage(
  GoRouterState state,
  Widget Function({required String owner, required String repo}) constructor,
) => constructor(
  owner: state.pathParameters['owner'] ?? '',
  repo: state.pathParameters['repo'] ?? '',
);

/// 额外需要一个整数路径参数的页面；参数非法时退回错误页（正常已被 redirect 拦截）。
AppCardPage _intPage(
  GoRouterState state,
  String parameter,
  String Function(String owner, String repo) listLocation,
  Widget Function(String owner, String repo, int value) constructor,
) {
  final owner = state.pathParameters['owner'] ?? '';
  final repo = state.pathParameters['repo'] ?? '';
  final value = intPathParameter(state, parameter);
  if (value == null) {
    return AppCardPage(
      key: state.pageKey,
      name: state.name,
      child: RouteErrorPage(location: listLocation(owner, repo)),
    );
  }
  return cardPage(state, constructor(owner, repo, value));
}
