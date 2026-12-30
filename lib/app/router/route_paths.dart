/// 路由路径与名称集中定义（禁止在页面中硬编码路由字符串）。
abstract final class RoutePaths {
  // ---- 底部导航 Shell 分支 ----
  static const String feed = '/feed';
  static const String search = '/search';
  static const String downloads = '/downloads';
  static const String library = '/library';
  static const String settings = '/settings';

  // ---- 设置子路由 ----
  static const String translationProviders = '/settings/providers';
  static const String translationProviderEdit = '/settings/providers/edit';

  // ---- 详情页及子路由（文件路径含斜杠，go_router 18 中由路由层把 :path* 转为正则约束 :path(.*)）----
  static const String repoPattern = '/repo/:owner/:repo';
  static const String issuesPattern = '/repo/:owner/:repo/issues';
  static const String issueDetailPattern = '/repo/:owner/:repo/issues/:number';
  static const String pullsPattern = '/repo/:owner/:repo/pulls';
  static const String pullDetailPattern = '/repo/:owner/:repo/pulls/:number';
  static const String actionsPattern = '/repo/:owner/:repo/actions';
  static const String actionRunDetailPattern = '/repo/:owner/:repo/actions/:runId';
  static const String contributorsPattern = '/repo/:owner/:repo/contributors';
  static const String stargazersPattern = '/repo/:owner/:repo/stargazers';
  static const String commitsPattern = '/repo/:owner/:repo/commits';
  static const String commitDetailPattern = '/repo/:owner/:repo/commits/:sha';
  static const String treePattern = '/repo/:owner/:repo/tree/:path*';
  static const String blobPattern = '/repo/:owner/:repo/blob/:path*';

  static String repo(String owner, String repo) => '/repo/$owner/$repo';
  static String issues(String owner, String repo) => '/repo/$owner/$repo/issues';
  static String issueDetail(String owner, String repo, int number) =>
      '/repo/$owner/$repo/issues/$number';
  static String pulls(String owner, String repo) => '/repo/$owner/$repo/pulls';
  static String pullDetail(String owner, String repo, int number) =>
      '/repo/$owner/$repo/pulls/$number';
  static String actions(String owner, String repo) => '/repo/$owner/$repo/actions';
  static String actionRunDetail(String owner, String repo, int runId) =>
      '/repo/$owner/$repo/actions/$runId';
  static String contributors(String owner, String repo) =>
      '/repo/$owner/$repo/contributors';
  static String stargazers(String owner, String repo) =>
      '/repo/$owner/$repo/stargazers';
  static String commits(String owner, String repo) => '/repo/$owner/$repo/commits';
  static String commitDetail(String owner, String repo, String sha) =>
      '/repo/$owner/$repo/commits/$sha';
  static String tree(String owner, String repo, {String path = '', String? ref}) {
    final buffer = StringBuffer('/repo/$owner/$repo/tree');
    if (path.isNotEmpty) {
      final segments = path.split('/').map(Uri.encodeComponent);
      buffer.write('/${segments.join('/')}');
    }
    if (ref != null && ref.isNotEmpty) {
      buffer.write('?ref=${Uri.encodeQueryComponent(ref)}');
    }
    return buffer.toString();
  }

  static String blob(String owner, String repo, {required String path, String? ref}) {
    final segments = path.split('/').map(Uri.encodeComponent);
    final buffer = StringBuffer('/repo/$owner/$repo/blob/${segments.join('/')}');
    if (ref != null && ref.isNotEmpty) {
      buffer.write('?ref=${Uri.encodeQueryComponent(ref)}');
    }
    return buffer.toString();
  }
}

/// 命名路由名称（context.pushNamed / context.goNamed 使用）。
abstract final class RouteNames {
  static const String feed = 'feed';
  static const String search = 'search';
  static const String downloads = 'downloads';
  static const String library = 'library';
  static const String settings = 'settings';
  static const String translationProviders = 'translation-providers';
  static const String translationProviderEdit = 'translation-provider-edit';
  static const String repo = 'repo';
  static const String issueList = 'issue-list';
  static const String issueDetail = 'issue-detail';
  static const String pullList = 'pull-list';
  static const String pullDetail = 'pull-detail';
  static const String actions = 'actions';
  static const String actionRunDetail = 'action-run-detail';
  static const String contributors = 'contributors';
  static const String stargazers = 'stargazers';
  static const String commits = 'commits';
  static const String commitDetail = 'commit-detail';
  static const String tree = 'tree';
  static const String blob = 'blob';
}
