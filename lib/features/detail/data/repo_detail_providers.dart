import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:ming_store/core/network/github_models.dart';
import 'package:ming_store/core/providers/github_provider.dart';
import 'package:ming_store/core/providers/settings_provider.dart';

import 'package:ming_store/features/feed/data/feed_providers.dart' show noAutomaticRetry;

part 'repo_detail_providers.g.dart';

/// 仓库详情（保活：Tab 切换与子页面共享同一份数据，不重复请求）。
@Riverpod(keepAlive: true, retry: noAutomaticRetry)
Future<GitHubRepo> repoDetail(Ref ref, String owner, String repo) {
  return ref.watch(githubApiProvider).getRepo(owner, repo);
}

/// 指定分支（`gitRef` 为空表示默认分支）的 README 原文。
@Riverpod(keepAlive: true, retry: noAutomaticRetry)
Future<String> repoReadme(
  Ref ref,
  String owner,
  String repo,
  String gitRef,
) {
  return ref.watch(githubApiProvider).getReadme(
    owner: owner,
    repo: repo,
    ref: gitRef.isEmpty ? null : gitRef,
  );
}

/// 当前分支：按 owner/repo 区分；详情页加载完成后默认为仓库默认分支。
///
/// 可在测试中用 `repoBranchProvider(owner, repo).overrideWithBuild(...)` 覆盖。
@riverpod
class RepoBranch extends _$RepoBranch {
  /// 用户手动选择过的分支；详情重新加载时保留，不被默认分支覆盖。
  String? _selected;

  @override
  String build(String owner, String repo) {
    final selected = _selected;
    if (selected != null) {
      return selected;
    }
    final detail = ref.watch(repoDetailProvider(owner, repo));
    return switch (detail) {
      AsyncData<GitHubRepo>(:final value) => value.defaultBranch,
      _ => 'main',
    };
  }

  /// 切换分支；代码 / 提交 / README 随之切换。
  void setBranch(String branch) {
    if (branch.isNotEmpty && branch != state) {
      _selected = branch;
      state = branch;
    }
  }
}

/// README 查看模式：译文 / 原文。默认值取自设置的 `preferTranslatedReadme`。
enum ReadmeTextMode { translated, original }

@riverpod
class ReadmeViewMode extends _$ReadmeViewMode {
  @override
  ReadmeTextMode build(String owner, String repo) {
    final preferTranslated = ref.watch(
      settingsProvider.select((settings) => settings.preferTranslatedReadme),
    );
    return preferTranslated
        ? ReadmeTextMode.translated
        : ReadmeTextMode.original;
  }

  void set(ReadmeTextMode mode) {
    state = mode;
  }
}

/// 分支列表（保活：重复打开切换菜单不重复请求）。
@Riverpod(keepAlive: true, retry: noAutomaticRetry)
Future<List<BranchInfo>> branches(Ref ref, String owner, String repo) {
  return ref.watch(githubApiProvider).listBranches(owner: owner, repo: repo);
}

/// 最新 Release；仓库没有发布版本时为 null。
@Riverpod(retry: noAutomaticRetry)
Future<ReleaseInfo?> latestRelease(Ref ref, String owner, String repo) {
  return ref.watch(githubApiProvider).getLatestRelease(owner, repo);
}
