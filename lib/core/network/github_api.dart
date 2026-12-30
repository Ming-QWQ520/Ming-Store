import 'package:ming_store/core/network/github_models.dart';

/// 首页信息流排序。
enum FeedSort {
  /// Star 数最多。
  stars,

  /// 最近更新。
  updated,

  /// 最近创建。
  created,
}

/// 搜索排序。
enum SearchSort { bestMatch, stars, forks, updated }

/// 议题 / 拉取请求状态筛选。
enum IssueStateFilter { open, closed, all }

/// 议题 / 拉取请求排序。
enum IssueSort { created, updated, comments }

/// 分页结果（含是否还有下一页的判断依据）。
class Page<T> {
  const Page({required this.items, required this.page, required this.perPage, required this.hasMore});

  final List<T> items;
  final int page;
  final int perPage;

  /// GitHub 多数列表接口不返回总数，按「本页条数 == perPage」推断还有下一页。
  final bool hasMore;
}

/// GitHub REST API 抽象接口（Data 层实现，UI 层只依赖此接口）。
///
/// 所有方法抛出 [AppException] 子类：网络错误 / 超时 / 速率限制 / 无权限。
abstract class GitHubApi {
  const GitHubApi();

  Future<GitHubRepo> getRepo(String owner, String repo);

  Future<Page<GitHubRepo>> searchRepositories({
    required String query,
    SearchSort sort,
    String order,
    int page,
    int perPage,
    String? language,
    int? minStars,
    DateTime? createdAfter,
    DateTime? pushedAfter,
  });

  /// 首页信息流：近期热门 / 最近更新 / 最近创建。
  Future<Page<GitHubRepo>> listFeedRepositories({
    FeedSort sort,
    String? language,
    int page,
    int perPage,
  });

  /// 返回 [Page]：`hasMore` 按接口原始条数判断，避免过滤掉 PR 后被误判为没有下一页。
  Future<Page<GitHubIssue>> listIssues({
    required String owner,
    required String repo,
    IssueStateFilter state,
    String? labels,
    IssueSort sort,
    int page,
    int perPage,
  });

  Future<GitHubIssue> getIssue(String owner, String repo, int number);

  Future<List<GitHubComment>> listIssueComments({
    required String owner,
    required String repo,
    required int number,
    int page,
    int perPage,
  });

  Future<List<GitHubIssue>> listPulls({
    required String owner,
    required String repo,
    IssueStateFilter state,
    IssueSort sort,
    int page,
    int perPage,
  });

  Future<GitHubIssue> getPull(String owner, String repo, int number);

  Future<List<PullRequestFile>> listPullFiles({
    required String owner,
    required String repo,
    required int number,
    int page,
    int perPage,
  });

  Future<List<WorkflowRun>> listWorkflowRuns({
    required String owner,
    required String repo,
    String? branch,
    int page,
    int perPage,
  });

  Future<WorkflowRun> getWorkflowRun(String owner, String repo, int runId);

  Future<List<WorkflowJob>> listWorkflowJobs(String owner, String repo, int runId);

  Future<List<GitHubContributor>> listContributors({
    required String owner,
    required String repo,
    int page,
    int perPage,
  });

  Future<List<BranchInfo>> listBranches({required String owner, required String repo});

  /// 目录或文件元信息；[path] 为空字符串表示根目录。
  Future<List<RepoContent>> listContents({
    required String owner,
    required String repo,
    String path,
    String? ref,
  });

  /// 读取文本文件内容（优先 base64 content，否则走 download_url，可经 gh-proxy）。
  Future<String> readFileText({
    required String owner,
    required String repo,
    required String path,
    String? ref,
  });

  Future<List<GitHubCommit>> listCommits({
    required String owner,
    required String repo,
    String? sha,
    int page,
    int perPage,
  });

  Future<CommitDetail> getCommit(String owner, String repo, String sha);

  /// 默认分支（或指定分支）的 README Markdown 原文；不存在时抛出 [AppException]。
  Future<String> getReadme({required String owner, required String repo, String? ref});

  Future<ReleaseInfo?> getLatestRelease(String owner, String repo);

  Future<List<ReleaseInfo>> listReleases({
    required String owner,
    required String repo,
    int page,
    int perPage,
  });

  Future<List<GitHubUser>> listStargazers({
    required String owner,
    required String repo,
    int page,
    int perPage,
  });
}
