import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:ming_store/core/network/github_api.dart';
import 'package:ming_store/core/network/github_models.dart';
import 'package:ming_store/core/providers/github_provider.dart';

import 'package:ming_store/features/detail/data/repo_list_providers.dart';
import 'package:ming_store/features/feed/data/feed_providers.dart' show noAutomaticRetry;

part 'repo_item_providers.g.dart';

/// 议题详情（保活：从列表返回不重复请求）。
@Riverpod(keepAlive: true, retry: noAutomaticRetry)
Future<GitHubIssue> issue(Ref ref, String owner, String repo, int number) {
  return ref.watch(githubApiProvider).getIssue(owner, repo, number);
}

/// 议题 / 拉取请求评论（分页）。
@Riverpod(keepAlive: true, retry: noAutomaticRetry)
class IssueComments extends _$IssueComments {
  @override
  Future<PagedState<GitHubComment>> build(
    String owner,
    String repo,
    int number,
  ) async {
    final page = await _fetch(1);
    return PagedState.fromPage(page);
  }

  Future<Page<GitHubComment>> _fetch(int page) async => pageFromList(
    await ref.read(githubApiProvider).listIssueComments(
      owner: owner,
      repo: repo,
      number: number,
      page: page,
      perPage: listPageSize,
    ),
    page,
  );

  Future<void> loadMore() => appendPage<GitHubComment>(
    current: state,
    latest: () => state.value,
    fetch: _fetch,
    emit: (next) => state = AsyncData(next),
    isMounted: () => ref.mounted,
  );
}

/// 拉取请求详情（保活）。
@Riverpod(keepAlive: true, retry: noAutomaticRetry)
Future<GitHubIssue> pull(Ref ref, String owner, String repo, int number) {
  return ref.watch(githubApiProvider).getPull(owner, repo, number);
}

/// 拉取请求的变更文件（分页）。
@Riverpod(keepAlive: true, retry: noAutomaticRetry)
class PullFiles extends _$PullFiles {
  @override
  Future<PagedState<PullRequestFile>> build(
    String owner,
    String repo,
    int number,
  ) async {
    final page = await _fetch(1);
    return PagedState.fromPage(page);
  }

  Future<Page<PullRequestFile>> _fetch(int page) async => pageFromList(
    await ref.read(githubApiProvider).listPullFiles(
      owner: owner,
      repo: repo,
      number: number,
      page: page,
      perPage: listPageSize,
    ),
    page,
  );

  Future<void> loadMore() => appendPage<PullRequestFile>(
    current: state,
    latest: () => state.value,
    fetch: _fetch,
    emit: (next) => state = AsyncData(next),
    isMounted: () => ref.mounted,
  );
}

/// 某次工作流运行（保活）。
@Riverpod(keepAlive: true, retry: noAutomaticRetry)
Future<WorkflowRun> workflowRun(Ref ref, String owner, String repo, int runId) {
  return ref.watch(githubApiProvider).getWorkflowRun(owner, repo, runId);
}

/// 某次运行的 Job 列表（保活；接口不分页）。
@Riverpod(keepAlive: true, retry: noAutomaticRetry)
Future<List<WorkflowJob>> workflowJobs(Ref ref, String owner, String repo, int runId) {
  return ref.watch(githubApiProvider).listWorkflowJobs(owner, repo, runId);
}

/// 提交详情：提交信息、统计与文件变更（保活）。
@Riverpod(keepAlive: true, retry: noAutomaticRetry)
Future<CommitDetail> commitDetail(Ref ref, String owner, String repo, String sha) {
  return ref.watch(githubApiProvider).getCommit(owner, repo, sha);
}

/// 仓库文本文件内容（保活）。
@Riverpod(keepAlive: true, retry: noAutomaticRetry)
Future<String> fileText(
  Ref ref,
  String owner,
  String repo,
  String path,
  String gitRef,
) {
  return ref.watch(githubApiProvider).readFileText(
    owner: owner,
    repo: repo,
    path: path,
    ref: gitRef.isEmpty ? null : gitRef,
  );
}
