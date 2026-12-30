import 'package:dio/dio.dart';
import 'package:ming_store/core/error/app_exception.dart';
import 'package:ming_store/core/network/github_api.dart';
import 'package:ming_store/core/network/github_file_reader.dart';
import 'package:ming_store/core/network/github_models.dart';
import 'package:ming_store/core/network/github_requester.dart';
import 'package:ming_store/core/network/github_search_query.dart';

part 'github_api_impl_issues.dart';

/// GitHub REST API（`https://api.github.com`）实现。
///
/// 令牌只在请求 api.github.com 时携带；通过 gh-proxy 拉取原始文件时不带令牌。
class GitHubApiImpl extends GitHubApi with _IssueEndpoints {
  GitHubApiImpl({
    required Dio dio,
    required this.useGhProxy,
    this.token = '',
    DateTime Function()? now,
  }) : _dio = dio,
       _now = now ?? DateTime.now;

  static const String baseUrl = 'https://api.github.com';
  static const String userAgent = 'Ming-Store/1.0';
  static const Duration connectTimeout = Duration(seconds: 15);
  static const Duration receiveTimeout = Duration(seconds: 30);

  /// 默认请求配置：基址、GitHub 要求的请求头与超时；供 Dio Provider 与测试复用。
  static BaseOptions baseOptions() => BaseOptions(
    baseUrl: baseUrl,
    connectTimeout: connectTimeout,
    receiveTimeout: receiveTimeout,
    responseType: ResponseType.json,
    headers: <String, Object>{
      'Accept': 'application/vnd.github+json',
      'X-GitHub-Api-Version': '2022-11-28',
      'User-Agent': userAgent,
    },
  );

  final Dio _dio;
  final String token;
  final bool useGhProxy;
  final DateTime Function() _now;

  // 延迟初始化以便复用同一个 Dio 与请求器实例。
  @override
  late final GitHubRequester _requester = GitHubRequester(
    dio: _dio,
    token: token,
  );
  late final GitHubFileReader _files = GitHubFileReader(
    requester: _requester,
    dio: _dio,
    useGhProxy: useGhProxy,
  );

  // ---------------------------------------------------------------- 仓库 / 搜索

  @override
  Future<GitHubRepo> getRepo(String owner, String repo) async =>
      GitHubRepo.fromJson(
        GitHubRequester.asMap(
          await _requester.get('/repos/$owner/$repo'),
          'repo',
        ),
      );

  @override
  Future<Page<GitHubRepo>> searchRepositories({
    required String query,
    SearchSort sort = SearchSort.bestMatch,
    String order = 'desc',
    int page = 1,
    int perPage = 20,
    String? language,
    int? minStars,
    DateTime? createdAfter,
    DateTime? pushedAfter,
  }) => _searchPage(
    GitHubSearchQuery.search(
      query: query,
      language: language,
      minStars: minStars,
      createdAfter: createdAfter,
      pushedAfter: pushedAfter,
    ),
    sort: GitHubSearchQuery.sortParam(sort),
    order: order,
    page: page,
    perPage: perPage,
  );

  @override
  Future<Page<GitHubRepo>> listFeedRepositories({
    FeedSort sort = FeedSort.stars,
    String? language,
    int page = 1,
    int perPage = 15,
  }) => _searchPage(
    GitHubSearchQuery.feed(sort, now: _now(), language: language),
    sort: GitHubSearchQuery.feedSortParam(sort),
    order: 'desc',
    page: page,
    perPage: perPage,
  );

  /// 搜索接口返回 `total_count`，可以精确判断是否还有下一页。
  Future<Page<GitHubRepo>> _searchPage(
    String q, {
    required String? sort,
    required String order,
    required int page,
    required int perPage,
  }) async {
    final pageNumber = GitHubRequester.pageNumber(page);
    final size = GitHubRequester.pageSize(perPage);
    final data = GitHubRequester.asMap(
      await _requester.get(
        '/search/repositories',
        query: <String, Object?>{
          'q': q,
          if (sort != null) 'sort': sort,
          'order': order,
          'page': pageNumber,
          'per_page': size,
        },
      ),
      'search',
    );
    final items = GitHubRequester.asList(data['items'], 'items')
        .map(GitHubRepo.fromJson)
        .toList(growable: false);
    final total = data['total_count'];
    // 搜索接口最多返回前 1000 条：之后的页 total_count 仍然很大但 items 为空，必须视为没有下一页。
    final hasMore = total is num && total >= 0
        ? items.isNotEmpty && pageNumber * size < total
        : items.length >= size;
    return Page<GitHubRepo>(
      items: items,
      page: pageNumber,
      perPage: size,
      hasMore: hasMore,
    );
  }

  // ---------------------------------------------------------------- Actions / 贡献者 / 分支

  @override
  Future<List<WorkflowRun>> listWorkflowRuns({
    required String owner,
    required String repo,
    String? branch,
    int page = 1,
    int perPage = 20,
  }) async {
    final data = GitHubRequester.asMap(
      await _requester.get(
        '/repos/$owner/$repo/actions/runs',
        query: <String, Object?>{
          if (branch != null && branch.isNotEmpty) 'branch': branch,
          ...GitHubRequester.paging(page, perPage),
        },
      ),
      'workflow_runs',
    );
    return GitHubRequester.asList(data['workflow_runs'], 'workflow_runs')
        .map(WorkflowRun.fromJson)
        .toList(growable: false);
  }

  @override
  Future<WorkflowRun> getWorkflowRun(String owner, String repo, int runId) async =>
      WorkflowRun.fromJson(
        GitHubRequester.asMap(
          await _requester.get('/repos/$owner/$repo/actions/runs/$runId'),
          'run',
        ),
      );

  @override
  Future<List<WorkflowJob>> listWorkflowJobs(
    String owner,
    String repo,
    int runId,
  ) async {
    final data = GitHubRequester.asMap(
      await _requester.get(
        '/repos/$owner/$repo/actions/runs/$runId/jobs',
        query: const <String, Object?>{'per_page': GitHubRequester.maxPerPage},
      ),
      'jobs',
    );
    return GitHubRequester.asList(data['jobs'], 'jobs')
        .map(WorkflowJob.fromJson)
        .toList(growable: false);
  }

  @override
  Future<List<GitHubContributor>> listContributors({
    required String owner,
    required String repo,
    int page = 1,
    int perPage = 20,
  }) async => (await _requester.list(
    '/repos/$owner/$repo/contributors',
    GitHubRequester.paging(page, perPage),
    'contributors',
  )).map(GitHubContributor.fromJson).toList(growable: false);

  @override
  Future<List<BranchInfo>> listBranches({
    required String owner,
    required String repo,
  }) async => (await _requester.list(
    '/repos/$owner/$repo/branches',
    const <String, Object?>{'per_page': GitHubRequester.maxPerPage},
    'branches',
  )).map(BranchInfo.fromJson).toList(growable: false);

  // ---------------------------------------------------------------- 代码 / 文件

  @override
  Future<List<RepoContent>> listContents({
    required String owner,
    required String repo,
    String path = '',
    String? ref,
  }) async {
    final data = await _requester.get(
      '/repos/$owner/$repo/contents${GitHubRequester.encodedPath(path)}',
      query: GitHubRequester.refQuery(ref),
    );
    if (data is List) {
      return GitHubRequester.asList(
        data,
        'contents',
      ).map(RepoContent.fromJson).toList(growable: false);
    }
    return <RepoContent>[
      RepoContent.fromJson(GitHubRequester.asMap(data, 'contents')),
    ];
  }

  @override
  Future<String> readFileText({
    required String owner,
    required String repo,
    String path = '',
    String? ref,
  }) => _files.fileText(owner, repo, path, ref);

  @override
  Future<List<GitHubCommit>> listCommits({
    required String owner,
    required String repo,
    String? sha,
    int page = 1,
    int perPage = 20,
  }) async => (await _requester.list(
    '/repos/$owner/$repo/commits',
    <String, Object?>{
      if (sha != null && sha.isNotEmpty) 'sha': sha,
      ...GitHubRequester.paging(page, perPage),
    },
    'commits',
  )).map(GitHubCommit.fromJson).toList(growable: false);

  @override
  Future<CommitDetail> getCommit(String owner, String repo, String sha) async =>
      CommitDetail.fromJson(
        GitHubRequester.asMap(
          await _requester.get('/repos/$owner/$repo/commits/$sha'),
          'commit',
        ),
      );

  // ---------------------------------------------------------------- README / Release

  @override
  Future<String> getReadme({
    required String owner,
    required String repo,
    String? ref,
  }) => _files.readmeText(owner, repo, ref);

  @override
  Future<ReleaseInfo?> getLatestRelease(String owner, String repo) async {
    try {
      return ReleaseInfo.fromJson(
        GitHubRequester.asMap(
          await _requester.get('/repos/$owner/$repo/releases/latest'),
          'release',
        ),
      );
    } on ServerException catch (e) {
      // 仓库没有正式发布（或只有 prerelease）时 GitHub 返回 404，属于正常情况。
      if (e.statusCode == 404) return null;
      rethrow;
    }
  }

  @override
  Future<List<ReleaseInfo>> listReleases({
    required String owner,
    required String repo,
    int page = 1,
    int perPage = 20,
  }) async => (await _requester.list(
    '/repos/$owner/$repo/releases',
    GitHubRequester.paging(page, perPage),
    'releases',
  )).map(ReleaseInfo.fromJson).toList(growable: false);

  @override
  Future<List<GitHubUser>> listStargazers({
    required String owner,
    required String repo,
    int page = 1,
    int perPage = 20,
  }) async => (await _requester.list(
    '/repos/$owner/$repo/stargazers',
    GitHubRequester.paging(page, perPage),
    'stargazers',
  )).map(GitHubUser.fromJson).toList(growable: false);
}
