part of 'github_api_impl.dart';

/// Issue 与 PR 接口。
///
/// 以 `part` + mixin 的方式拆分 [GitHubApiImpl]，避免单文件超过 400 行；
/// 同一库内可直接访问 `_requester`，无需委托样板代码。
mixin _IssueEndpoints on GitHubApi {
  GitHubRequester get _requester;

  @override
  Future<Page<GitHubIssue>> listIssues({
    required String owner,
    required String repo,
    IssueStateFilter state = IssueStateFilter.open,
    String? labels,
    IssueSort sort = IssueSort.created,
    int page = 1,
    int perPage = 30,
  }) async {
    final items = await _requester.list(
      '/repos/$owner/$repo/issues',
      <String, Object?>{
        'state': state.name,
        'sort': _issueSort(sort),
        'direction': 'desc',
        if (labels != null && labels.isNotEmpty) 'labels': labels,
        ...GitHubRequester.paging(page, perPage),
      },
      'issues',
    );
    // issues 接口会把 PR 一并返回，这里只保留真正的 Issue；
    // 是否还有下一页必须按过滤前的原始条数判断。
    return Page<GitHubIssue>(
      items: items
          .map(GitHubIssue.fromJson)
          .where((issue) => !issue.isPullRequest)
          .toList(growable: false),
      page: page,
      perPage: perPage,
      hasMore: items.length >= perPage,
    );
  }

  @override
  Future<GitHubIssue> getIssue(String owner, String repo, int number) async =>
      GitHubIssue.fromJson(
        GitHubRequester.asMap(
          await _requester.get('/repos/$owner/$repo/issues/$number'),
          'issue',
        ),
      );

  @override
  Future<List<GitHubComment>> listIssueComments({
    required String owner,
    required String repo,
    required int number,
    int page = 1,
    int perPage = 30,
  }) async => (await _requester.list(
    '/repos/$owner/$repo/issues/$number/comments',
    GitHubRequester.paging(page, perPage),
    'comments',
  )).map(GitHubComment.fromJson).toList(growable: false);

  @override
  Future<List<GitHubIssue>> listPulls({
    required String owner,
    required String repo,
    IssueStateFilter state = IssueStateFilter.open,
    IssueSort sort = IssueSort.created,
    int page = 1,
    int perPage = 30,
  }) async {
    final items = await _requester.list(
      '/repos/$owner/$repo/pulls',
      <String, Object?>{
        'state': state.name,
        // pulls 接口不支持 sort=comments（会返回 422）；popularity 即按评论数排序。
        'sort': sort == IssueSort.comments ? 'popularity' : _issueSort(sort),
        'direction': 'desc',
        ...GitHubRequester.paging(page, perPage),
      },
      'pulls',
    );
    return items.map(_pullFromJson).toList(growable: false);
  }

  @override
  Future<GitHubIssue> getPull(String owner, String repo, int number) async =>
      _pullFromJson(
        GitHubRequester.asMap(
          await _requester.get('/repos/$owner/$repo/pulls/$number'),
          'pull',
        ),
      );

  @override
  Future<List<PullRequestFile>> listPullFiles({
    required String owner,
    required String repo,
    required int number,
    int page = 1,
    int perPage = 30,
  }) async => (await _requester.list(
    '/repos/$owner/$repo/pulls/$number/files',
    GitHubRequester.paging(page, perPage),
    'pull_files',
  )).map(PullRequestFile.fromJson).toList(growable: false);

  /// pulls 接口的响应没有 `pull_request` 字段，这里补上占位对象，
  /// 让 [GitHubIssue.isPullRequest] 在列表与详情中都为真。
  static GitHubIssue _pullFromJson(Map<String, Object?> json) =>
      GitHubIssue.fromJson(<String, Object?>{
        ...json,
        'pull_request': json['pull_request'] ?? const <String, Object?>{},
      });

  static String _issueSort(IssueSort sort) => switch (sort) {
    IssueSort.created => 'created',
    IssueSort.updated => 'updated',
    IssueSort.comments => 'comments',
  };
}
