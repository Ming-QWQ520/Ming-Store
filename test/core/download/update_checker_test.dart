import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ming_store/core/database/library_models.dart';
import 'package:ming_store/core/error/app_exception.dart';
import 'package:ming_store/core/network/github_api.dart';
import 'package:ming_store/core/network/github_models.dart';
import 'package:ming_store/core/providers/github_provider.dart';
import 'package:ming_store/core/download/update_checker.dart';

ReleaseInfo release(String tag, {List<ReleaseAsset> assets = const []}) {
  return ReleaseInfo(
    tagName: tag,
    name: 'Release $tag',
    body: 'changelog',
    htmlUrl: 'https://github.com/o/r/releases/tag/$tag',
    publishedAt: DateTime(2026, 1, 1),
    prerelease: false,
    draft: false,
    assets: assets,
  );
}

/// 只实现 getLatestRelease 的伪 GitHubApi，其余方法不应被调用。
class FakeGitHubApi implements GitHubApi {
  FakeGitHubApi({this.result, this.error});

  Future<ReleaseInfo?> Function()? result;
  final AppException? error;
  int calls = 0;

  @override
  Future<ReleaseInfo?> getLatestRelease(String owner, String repo) {
    calls++;
    if (error != null) throw error!;
    return result == null ? Future.value(null) : result!();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) {
    throw UnimplementedError('测试中不应调用 ${invocation.memberName}');
  }
}

void main() {
  group('updateCheckProvider', () {
    test('最新 tag 与本地不同时 hasUpdate 为 true，并携带最新 Release', () async {
      final api = FakeGitHubApi(result: () async => release('v2.0.0'));
      final container = ProviderContainer(
        overrides: [githubApiProvider.overrideWith((ref) => api)],
      );
      addTearDown(container.dispose);
      final result = await container.read(updateCheckProvider('o', 'r', 'v1.0.0').future);
      expect(result.owner, 'o');
      expect(result.repo, 'r');
      expect(result.currentTag, 'v1.0.0');
      expect(result.hasUpdate, isTrue);
      expect(result.latestTag, 'v2.0.0');
      expect(result.latestRelease?.tagName, 'v2.0.0');
      expect(result.error, isNull);
      expect(api.calls, 1);
    });

    test('tag 相同时没有更新', () async {
      final api = FakeGitHubApi(result: () async => release('v1.0.0'));
      final container = ProviderContainer(
        overrides: [githubApiProvider.overrideWith((ref) => api)],
      );
      addTearDown(container.dispose);
      final result = await container.read(updateCheckProvider('o', 'r', 'v1.0.0').future);
      expect(result.hasUpdate, isFalse);
      expect(result.latestRelease, isNotNull);
    });

    test('仓库没有 Release 时 latestRelease 为 null 且没有更新', () async {
      final api = FakeGitHubApi();
      final container = ProviderContainer(
        overrides: [githubApiProvider.overrideWith((ref) => api)],
      );
      addTearDown(container.dispose);
      final result = await container.read(updateCheckProvider('o', 'r', 'v1.0.0').future);
      expect(result.latestRelease, isNull);
      expect(result.hasUpdate, isFalse);
      expect(result.latestTag, isNull);
    });

    test('AppException 映射为 error 文案而不是让 Provider 进入错误态', () async {
      final api = FakeGitHubApi(
        error: RateLimitException(resetAt: DateTime(2026, 1, 2), statusCode: 403),
      );
      final container = ProviderContainer(
        overrides: [githubApiProvider.overrideWith((ref) => api)],
      );
      addTearDown(container.dispose);
      final result = await container.read(updateCheckProvider('o', 'r', 'v1.0.0').future);
      expect(result.latestRelease, isNull);
      expect(result.hasUpdate, isFalse);
      expect(result.error, isNotNull);
      expect(result.error, isNotEmpty);
    });

    test('非 AppException 的异常被包装为通用错误文案', () async {
      final api = FakeGitHubApi(result: () async => throw StateError('boom'));
      final container = ProviderContainer(
        overrides: [githubApiProvider.overrideWith((ref) => api)],
      );
      addTearDown(container.dispose);
      final result = await container.read(updateCheckProvider('o', 'r', 'v1.0.0').future);
      expect(result.error, toAppException(StateError('boom')).userMessage);
    });

    test('不同参数对应独立的缓存条目', () async {
      final api = FakeGitHubApi(result: () async => release('v2.0.0'));
      final container = ProviderContainer(
        overrides: [githubApiProvider.overrideWith((ref) => api)],
      );
      addTearDown(container.dispose);
      // 保持监听，避免 autoDispose 在两次读取之间回收缓存
      final subscription = container.listen(
        updateCheckProvider('o', 'r', 'v1.0.0'),
        (previous, next) {},
      );
      final first = await container.read(updateCheckProvider('o', 'r', 'v1.0.0').future);
      final again = await container.read(updateCheckProvider('o', 'r', 'v1.0.0').future);
      final other = await container.read(updateCheckProvider('o', 'r', 'v0.9.0').future);
      subscription.close();
      expect(identical(first, again), isTrue, reason: '同参数复用缓存');
      expect(identical(first, other), isFalse);
      expect(api.calls, 2);
    });
  });
}
