import 'dart:async';

import 'package:ming_store/core/network/github_api.dart';
import 'package:ming_store/core/network/github_models.dart';

import './fake_github_data.dart';

/// 测试用 GitHub API：返回固定数据并记录调用次数与参数。
///
/// 失败场景通过 [failures] 注入任意异常对象（如 `NetworkException`），
/// 失败 / 挂起配置按方法名生效。
class FakeGitHubApi implements GitHubApi {
  FakeGitHubApi({this.now}) {
    _seed();
  }

  final DateTime? now;

  DateTime get _now => now ?? DateTime(2026, 12, 30, 12);

  // ---- 可配置的返回数据 ----
  final List<GitHubRepo> feedRepos = <GitHubRepo>[];
  final List<GitHubRepo> searchRepos = <GitHubRepo>[];
  final Map<String, GitHubRepo> repos = <String, GitHubRepo>{};
  final List<GitHubIssue> issues = <GitHubIssue>[];
  final List<GitHubIssue> pulls = <GitHubIssue>[];
  final Map<int, GitHubIssue> issueByNumber = <int, GitHubIssue>{};
  final List<GitHubComment> comments = <GitHubComment>[];
  final List<PullRequestFile> pullFiles = <PullRequestFile>[];
  final List<WorkflowRun> runs = <WorkflowRun>[];
  final List<WorkflowJob> jobs = <WorkflowJob>[];
  final List<GitHubContributor> contributors = <GitHubContributor>[];
  final List<GitHubUser> stargazers = <GitHubUser>[];
  final List<GitHubCommit> commits = <GitHubCommit>[];
  final Map<String, List<RepoContent>> contentsByPath = <String, List<RepoContent>>{};
  final Map<String, CommitDetail> commitDetails = <String, CommitDetail>{};
  final Map<String, String> fileTexts = <String, String>{};
  final List<BranchInfo> branches = <BranchInfo>[];
  ReleaseInfo? latestRelease;
  String readme = '# README\n\nHello';

  /// 按方法名设置失败：`failures['listFeedRepositories'] = NetworkException()`。
  final Map<String, Object> failures = <String, Object>{};

  /// 按方法名挂起请求直到 Completer 完成，用于稳定测试加载态。
  final Map<String, Completer<void>> gates = <String, Completer<void>>{};

  /// 调用记录：方法名 + 参数摘要。
  final List<String> calls = <String>[];
  final List<String?> contentRefs = <String?>[];
  final List<String?> readmeRefs = <String?>[];
  final List<FeedSort> feedSorts = <FeedSort>[];
  final List<String?> feedLanguages = <String?>[];

  int count(String method) => calls.where((call) => call.startsWith('$method(')).length;

  void _seed() {
    for (var index = 0; index < 36; index++) {
      final repo = repoOf('ming', 'app$index', stars: index);
      feedRepos.add(repo);
      searchRepos.add(repo);
      repos[repo.fullName] = repo;
    }
    final main = repoOf('ming', 'store', description: 'A store', topics: const <String>['flutter', 'store']);
    repos[main.fullName] = main;
    branches.addAll(const <BranchInfo>[
      BranchInfo(name: 'main', sha: 'a', protected: true),
      BranchInfo(name: 'develop', sha: 'b', protected: false),
    ]);
    issues.addAll(fakeIssues(_now));
    for (final issue in issues) {
      issueByNumber[issue.number] = issue;
    }
    pulls.addAll(fakePulls(_now));
    commits.addAll(fakeCommits(_now));
    runs.addAll(fakeRuns(_now));
    contributors.addAll(fakeContributors());
    stargazers.addAll(fakeStargazers());
    jobs.add(const WorkflowJob(id: 1, name: 'build', status: 'completed', conclusion: 'success', startedAt: null, completedAt: null, htmlUrl: 'https://github.com/ming/store/actions/runs/1/job/1', runId: 1));
    contentsByPath[''] = <RepoContent>[
      fakeContent('lib', 'lib', 'dir'),
      fakeContent('README.md', 'README.md', 'file', size: 12),
    ];
    contentsByPath['lib'] = <RepoContent>[fakeContent('main.dart', 'lib/main.dart', 'file', size: 40)];
    contentsByPath['assets'] = <RepoContent>[];
    fileTexts['lib/main.dart'] = 'void main() {\n  print(1);\n}\n';
    fileTexts['logo.png'] = '';
    commitDetails['sha000'] = fakeCommitDetail(commits);
    latestRelease = fakeRelease(_now);
  }

  /// 构造仓库；时间取自 [_now] 以保证断言稳定。
  ///
  /// [description] 为空时使用默认文案 `Description of <name>`。
  GitHubRepo repoOf(
    String owner,
    String name, {
    String? description,
    int stars = 0,
    String language = 'Dart',
    List<String> topics = const <String>[],
    DateTime? pushedAt,
  }) => fakeRepo(
    owner,
    name,
    now: _now,
    description: description ?? 'Description of $name',
    stars: stars,
    language: language,
    topics: topics,
    pushedAt: pushedAt,
  );

  Future<void> _gate(String method) async {
    final gate = gates[method];
    if (gate != null) {
      await gate.future;
    }
  }

  void _check(String method) {
    calls.add('$method()');
    final failure = failures[method];
    if (failure != null) {
      throw failure;
    }
  }

  Page<T> _page<T>(List<T> all, int page, int perPage) {
    final start = (page - 1) * perPage;
    final items = start >= all.length
        ? <T>[]
        : all.sublist(start, (start + perPage).clamp(0, all.length));
    return Page<T>(items: items, page: page, perPage: perPage, hasMore: start + perPage < all.length);
  }

  @override
  Future<GitHubRepo> getRepo(String owner, String repo) async {
    _check('getRepo');
    return repos['$owner/$repo'] ??= repoOf(owner, repo);
  }

  @override
  Future<Page<GitHubRepo>> searchRepositories({
    required String query,
    SearchSort sort = SearchSort.bestMatch,
    String order = 'desc',
    int page = 1,
    int perPage = 30,
    String? language,
    int? minStars,
    DateTime? createdAfter,
    DateTime? pushedAfter,
  }) async {
    calls.add('searchRepositories(query=$query, page=$page, sort=${sort.name}, language=$language, minStars=$minStars, pushedAfter=${pushedAfter != null})');
    await _gate('searchRepositories');
    final failure = failures['searchRepositories'];
    if (failure != null) {
      throw failure;
    }
    return _page(searchRepos, page, perPage);
  }

  @override
  Future<Page<GitHubRepo>> listFeedRepositories({
    FeedSort sort = FeedSort.stars,
    String? language,
    int page = 1,
    int perPage = 30,
  }) async {
    calls.add('listFeedRepositories(page=$page, sort=${sort.name}, language=$language)');
    feedSorts.add(sort);
    feedLanguages.add(language);
    await _gate('listFeedRepositories');
    final failure = failures['listFeedRepositories'];
    if (failure != null) {
      throw failure;
    }
    return _page(feedRepos, page, perPage);
  }

  @override
  Future<List<GitHubIssue>> listIssues({
    required String owner,
    required String repo,
    IssueStateFilter state = IssueStateFilter.open,
    String? labels,
    IssueSort sort = IssueSort.created,
    int page = 1,
    int perPage = 30,
  }) async {
    calls.add('listIssues(state=${state.name}, labels=$labels, page=$page)');
    final failure = failures['listIssues'];
    if (failure != null) {
      throw failure;
    }
    final filtered = issues.where((issue) => state == IssueStateFilter.all || issue.state == state.name).toList();
    return _page(filtered, page, perPage).items;
  }

  @override
  Future<GitHubIssue> getIssue(String owner, String repo, int number) async {
    _check('getIssue');
    return issueByNumber[number] ??= issues.first;
  }

  @override
  Future<List<GitHubComment>> listIssueComments({
    required String owner,
    required String repo,
    required int number,
    int page = 1,
    int perPage = 30,
  }) async {
    calls.add('listIssueComments(page=$page)');
    return _page(comments, page, perPage).items;
  }

  @override
  Future<List<GitHubIssue>> listPulls({
    required String owner,
    required String repo,
    IssueStateFilter state = IssueStateFilter.open,
    IssueSort sort = IssueSort.created,
    int page = 1,
    int perPage = 30,
  }) async {
    calls.add('listPulls(state=${state.name}, page=$page)');
    final failure = failures['listPulls'];
    if (failure != null) {
      throw failure;
    }
    final filtered = pulls.where((pull) => state == IssueStateFilter.all || pull.state == state.name).toList();
    return _page(filtered, page, perPage).items;
  }

  @override
  Future<GitHubIssue> getPull(String owner, String repo, int number) async {
    _check('getPull');
    return pulls[(number - 1).clamp(0, pulls.length - 1)];
  }

  @override
  Future<List<PullRequestFile>> listPullFiles({
    required String owner,
    required String repo,
    required int number,
    int page = 1,
    int perPage = 30,
  }) async {
    calls.add('listPullFiles(page=$page)');
    return _page(pullFiles, page, perPage).items;
  }

  @override
  Future<List<WorkflowRun>> listWorkflowRuns({
    required String owner,
    required String repo,
    String? branch,
    int page = 1,
    int perPage = 30,
  }) async {
    calls.add('listWorkflowRuns(branch=$branch, page=$page)');
    final failure = failures['listWorkflowRuns'];
    if (failure != null) {
      throw failure;
    }
    return _page(runs, page, perPage).items;
  }

  @override
  Future<WorkflowRun> getWorkflowRun(String owner, String repo, int runId) async {
    _check('getWorkflowRun');
    return runs[(runId - 1).clamp(0, runs.length - 1)];
  }

  @override
  Future<List<WorkflowJob>> listWorkflowJobs(String owner, String repo, int runId) async {
    _check('listWorkflowJobs');
    return jobs;
  }

  @override
  Future<List<GitHubContributor>> listContributors({
    required String owner,
    required String repo,
    int page = 1,
    int perPage = 30,
  }) async {
    calls.add('listContributors(page=$page)');
    return _page(contributors, page, perPage).items;
  }

  @override
  Future<List<BranchInfo>> listBranches({required String owner, required String repo}) async {
    _check('listBranches');
    final failure = failures['listBranches'];
    if (failure != null) {
      throw failure;
    }
    return branches;
  }

  @override
  Future<List<RepoContent>> listContents({
    required String owner,
    required String repo,
    String path = '',
    String? ref,
  }) async {
    calls.add('listContents(path=$path, ref=$ref)');
    contentRefs.add(ref);
    await _gate('listContents');
    final failure = failures['listContents'];
    if (failure != null) {
      throw failure;
    }
    return contentsByPath[path] ?? const <RepoContent>[];
  }

  @override
  Future<String> readFileText({
    required String owner,
    required String repo,
    required String path,
    String? ref,
  }) async {
    calls.add('readFileText(path=$path, ref=$ref)');
    final failure = failures['readFileText'];
    if (failure != null) {
      throw failure;
    }
    return fileTexts[path] ?? '';
  }

  @override
  Future<List<GitHubCommit>> listCommits({
    required String owner,
    required String repo,
    String? sha,
    int page = 1,
    int perPage = 30,
  }) async {
    calls.add('listCommits(sha=$sha, page=$page)');
    return _page(commits, page, perPage).items;
  }

  @override
  Future<CommitDetail> getCommit(String owner, String repo, String sha) async {
    _check('getCommit');
    return commitDetails[sha] ??= CommitDetail(
      commit: commits.first,
      statsAdditions: 0,
      statsDeletions: 0,
      statsTotal: 0,
      files: const <CommitFile>[],
    );
  }

  @override
  Future<String> getReadme({required String owner, required String repo, String? ref}) async {
    calls.add('getReadme(ref=$ref)');
    readmeRefs.add(ref);
    await _gate('getReadme');
    final failure = failures['getReadme'];
    if (failure != null) {
      throw failure;
    }
    return readme;
  }

  @override
  Future<ReleaseInfo?> getLatestRelease(String owner, String repo) async {
    _check('getLatestRelease');
    final failure = failures['getLatestRelease'];
    if (failure != null) {
      throw failure;
    }
    return latestRelease;
  }

  @override
  Future<List<ReleaseInfo>> listReleases({
    required String owner,
    required String repo,
    int page = 1,
    int perPage = 30,
  }) async {
    _check('listReleases');
    final release = latestRelease;
    return release == null ? const <ReleaseInfo>[] : <ReleaseInfo>[release];
  }

  @override
  Future<List<GitHubUser>> listStargazers({
    required String owner,
    required String repo,
    int page = 1,
    int perPage = 30,
  }) async {
    calls.add('listStargazers(page=$page)');
    return _page(stargazers, page, perPage).items;
  }
}
