import 'dart:developer' as developer;

import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:ming_store/core/network/github_api.dart';
import 'package:ming_store/core/network/github_models.dart';
import 'package:ming_store/core/providers/github_provider.dart';
import 'package:ming_store/features/feed/data/feed_providers.dart' show noAutomaticRetry;

part 'repo_list_providers.g.dart';

/// 列表分页大小：规范要求单次 20–30 条，避免触发速率限制。
const int listPageSize = 25;

/// 分页列表状态：已加载条目 + 页码 + 是否还有更多 + 追加进度。
class PagedState<T> {
  const PagedState({
    required this.items,
    this.page = 1,
    this.hasMore = false,
    this.isLoadingMore = false,
    this.loadMoreError,
  });

  factory PagedState.fromPage(Page<T> page) => PagedState<T>(
    items: page.items,
    page: page.page,
    hasMore: page.hasMore,
  );

  final List<T> items;
  final int page;
  final bool hasMore;
  final bool isLoadingMore;

  /// 追加下一页失败时的错误；已有条目保留。
  final Object? loadMoreError;

  bool get isEmpty => items.isEmpty;

  PagedState<T> copyWith({
    List<T>? items,
    int? page,
    bool? hasMore,
    bool? isLoadingMore,
    Object? loadMoreError,
    bool clearLoadMoreError = false,
  }) => PagedState<T>(
    items: items ?? this.items,
    page: page ?? this.page,
    hasMore: hasMore ?? this.hasMore,
    isLoadingMore: isLoadingMore ?? this.isLoadingMore,
    loadMoreError: clearLoadMoreError
        ? null
        : (loadMoreError ?? this.loadMoreError),
  );
}


/// 列表接口不返回分页信息：满页视为还有下一页。
Page<T> pageFromList<T>(List<T> items, int page) => Page<T>(
  items: items,
  page: page,
  perPage: listPageSize,
  hasMore: items.length >= listPageSize,
);

/// 分页 AsyncNotifier 追加下一页的公共逻辑。
///
/// [latest] 用于在请求期间列表被刷新（重建）后放弃过期的追加结果；
/// [isMounted] 用于 Notifier 已销毁时不再写状态。
Future<void> appendPage<T>({
  required AsyncValue<PagedState<T>> current,
  required PagedState<T>? Function() latest,
  required Future<Page<T>> Function(int page) fetch,
  required void Function(PagedState<T> state) emit,
  required bool Function() isMounted,
}) async {
  final data = switch (current) {
    AsyncData<PagedState<T>>(:final value) => value,
    _ => null,
  };
  if (data == null || !data.hasMore || data.isLoadingMore) {
    return;
  }
  final loading = data.copyWith(isLoadingMore: true, clearLoadMoreError: true);
  emit(loading);
  try {
    final page = await fetch(data.page + 1);
    if (!isMounted() || !identical(latest(), loading)) {
      return;
    }
    emit(
      loading.copyWith(
        items: [...data.items, ...page.items],
        page: page.page,
        hasMore: page.hasMore,
        isLoadingMore: false,
      ),
    );
  } on Object catch (error, stackTrace) {
    developer.log(
      '分页加载失败',
      name: 'paged_list',
      error: error,
      stackTrace: stackTrace,
    );
    if (!isMounted() || !identical(latest(), loading)) {
      return;
    }
    emit(loading.copyWith(isLoadingMore: false, loadMoreError: error));
  }
}

@Riverpod(keepAlive: true, retry: noAutomaticRetry)
class IssueList extends _$IssueList {
  @override
  Future<PagedState<GitHubIssue>> build(
    String owner,
    String repo,
    IssueStateFilter issueState,
    String labels,
    IssueSort sort,
  ) async {
    final page = await _fetch(1);
    return PagedState.fromPage(page);
  }

  Future<Page<GitHubIssue>> _fetch(int page) async => pageFromList(
    await ref.read(githubApiProvider).listIssues(
      owner: owner,
      repo: repo,
      state: issueState,
      labels: labels.isEmpty ? null : labels,
      sort: sort,
      page: page,
      perPage: listPageSize,
    ),
    page,
  );

  Future<void> loadMore() => appendPage<GitHubIssue>(
    current: state,
    latest: () => state.value,
    fetch: _fetch,
    emit: (next) => state = AsyncData(next),
    isMounted: () => ref.mounted,
  );
}

@Riverpod(keepAlive: true, retry: noAutomaticRetry)
class PullList extends _$PullList {
  @override
  Future<PagedState<GitHubIssue>> build(
    String owner,
    String repo,
    IssueStateFilter issueState,
    IssueSort sort,
  ) async {
    final page = await _fetch(1);
    return PagedState.fromPage(page);
  }

  Future<Page<GitHubIssue>> _fetch(int page) async => pageFromList(
    await ref.read(githubApiProvider).listPulls(
      owner: owner,
      repo: repo,
      state: issueState,
      sort: sort,
      page: page,
      perPage: listPageSize,
    ),
    page,
  );

  Future<void> loadMore() => appendPage<GitHubIssue>(
    current: state,
    latest: () => state.value,
    fetch: _fetch,
    emit: (next) => state = AsyncData(next),
    isMounted: () => ref.mounted,
  );
}

@Riverpod(keepAlive: true, retry: noAutomaticRetry)
class WorkflowRuns extends _$WorkflowRuns {
  @override
  Future<PagedState<WorkflowRun>> build(
    String owner,
    String repo,
    String? branch,
  ) async {
    final page = await _fetch(1);
    return PagedState.fromPage(page);
  }

  /// 接口只返回列表，按「满页视为还有下一页」推断分页信息。
  Future<Page<WorkflowRun>> _fetch(int page) async => pageFromList(
    await ref.read(githubApiProvider).listWorkflowRuns(
      owner: owner,
      repo: repo,
      branch: branch,
      page: page,
      perPage: listPageSize,
    ),
    page,
  );

  Future<void> loadMore() => appendPage<WorkflowRun>(
    current: state,
    latest: () => state.value,
    fetch: _fetch,
    emit: (next) => state = AsyncData(next),
    isMounted: () => ref.mounted,
  );
}

@Riverpod(keepAlive: true, retry: noAutomaticRetry)
class Contributors extends _$Contributors {
  @override
  Future<PagedState<GitHubContributor>> build(String owner, String repo) async {
    final page = await _fetch(1);
    return PagedState.fromPage(page);
  }

  Future<Page<GitHubContributor>> _fetch(int page) async => pageFromList(
    await ref.read(githubApiProvider).listContributors(
      owner: owner,
      repo: repo,
      page: page,
      perPage: listPageSize,
    ),
    page,
  );

  Future<void> loadMore() => appendPage<GitHubContributor>(
    current: state,
    latest: () => state.value,
    fetch: _fetch,
    emit: (next) => state = AsyncData(next),
    isMounted: () => ref.mounted,
  );
}

@Riverpod(keepAlive: true, retry: noAutomaticRetry)
class Commits extends _$Commits {
  @override
  Future<PagedState<GitHubCommit>> build(
    String owner,
    String repo,
    String gitRef,
  ) async {
    final page = await _fetch(1);
    return PagedState.fromPage(page);
  }

  Future<Page<GitHubCommit>> _fetch(int page) async => pageFromList(
    await ref.read(githubApiProvider).listCommits(
      owner: owner,
      repo: repo,
      sha: gitRef.isEmpty ? null : gitRef,
      page: page,
      perPage: listPageSize,
    ),
    page,
  );

  Future<void> loadMore() => appendPage<GitHubCommit>(
    current: state,
    latest: () => state.value,
    fetch: _fetch,
    emit: (next) => state = AsyncData(next),
    isMounted: () => ref.mounted,
  );
}

@Riverpod(keepAlive: true, retry: noAutomaticRetry)
class Stargazers extends _$Stargazers {
  @override
  Future<PagedState<GitHubUser>> build(String owner, String repo) async {
    final page = await _fetch(1);
    return PagedState.fromPage(page);
  }

  Future<Page<GitHubUser>> _fetch(int page) async => pageFromList(
    await ref.read(githubApiProvider).listStargazers(
      owner: owner,
      repo: repo,
      page: page,
      perPage: listPageSize,
    ),
    page,
  );

  Future<void> loadMore() => appendPage<GitHubUser>(
    current: state,
    latest: () => state.value,
    fetch: _fetch,
    emit: (next) => state = AsyncData(next),
    isMounted: () => ref.mounted,
  );
}

/// 当前分支某个目录的内容（`path` 为空表示根目录）。GitHub 该接口不分页。
@Riverpod(keepAlive: true, retry: noAutomaticRetry)
Future<List<RepoContent>> contents(
  Ref ref,
  String owner,
  String repo,
  String path,
  String gitRef,
) {
  return ref.watch(githubApiProvider).listContents(
    owner: owner,
    repo: repo,
    path: path,
    ref: gitRef.isEmpty ? null : gitRef,
  );
}
