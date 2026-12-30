import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:ming_store/core/database/library_models.dart';
import 'package:ming_store/core/database/library_repository.dart';
import 'package:ming_store/core/download/download_manager.dart';
import 'package:ming_store/core/download/download_models.dart';
import 'package:ming_store/core/download/release_checksums.dart';
import 'package:ming_store/core/download/update_checker.dart';
import 'package:ming_store/core/network/github_models.dart';
import 'package:ming_store/core/providers/github_provider.dart';
import 'package:ming_store/core/translation/translation_models.dart';
import 'package:ming_store/core/translation/translation_providers_notifier.dart';
import 'package:ming_store/features/feed/data/browse_history_providers.dart';
import 'package:ming_store/features/feed/data/favorites_providers.dart';

import 'package:ming_store/test/features/fake_github_api.dart';

/// 内存收藏存储。
class InMemoryFavoritesStore implements FavoritesStore {
  final Set<String> values = <String>{};

  @override
  Future<Set<String>> load() async => Set<String>.of(values);

  @override
  Future<void> add(String fullName) async {
    values.add(fullName);
  }

  @override
  Future<void> remove(String fullName) async {
    values.remove(fullName);
  }
}

/// 记录浏览历史的存储。
class RecordingBrowseHistoryStore implements BrowseHistoryStore {
  final List<String> recorded = <String>[];

  @override
  Future<void> record(String fullName) async {
    recorded.add(fullName);
  }
}

/// 记录入队参数的下载管理器。
class FakeDownloadManager extends DownloadManager {
  final List<DownloadTaskInfo> enqueued = <DownloadTaskInfo>[];

  @override
  DownloadManagerState build() => DownloadManagerState.empty;

  @override
  Future<String> enqueue({
    required String owner,
    required String repo,
    required String url,
    required String fileName,
    String releaseTag = '',
    bool isApk = false,
    String? expectedSha256,
  }) async {
    final id = 'task-${enqueued.length}';
    enqueued.add(DownloadTaskInfo(
      id: id,
      owner: owner,
      repo: repo,
      url: url,
      fileName: fileName,
      releaseTag: releaseTag,
      isApk: isApk,
      expectedSha256: expectedSha256,
      status: DownloadStatus.queued,
      progress: 0,
      downloadedBytes: 0,
      totalBytes: 0,
      speedBytesPerSecond: 0,
      createdAt: DateTime(2026),
    ));
    return id;
  }
}

/// 已配置 API Key 的翻译供应商。
TranslationProviderConfig configuredTranslationProvider({String id = 'deepseek'}) =>
    TranslationProviderConfig(
  id: id,
  name: 'Fake',
  baseUrl: 'https://example.com/chat/completions',
  apiKey: 'key',
  model: 'fake-model',
);

/// 所有浏览相关页面共用的覆盖：GitHub API、收藏 / 历史存储、Library、下载管理器。
List<Override> commonOverrides(
  FakeGitHubApi api, {
  InMemoryFavoritesStore? favorites,
  RecordingBrowseHistoryStore? history,
  FakeDownloadManager? downloads,
  List<LibraryEntry> libraryEntries = const <LibraryEntry>[],
}) => <Override>[
  githubApiProvider.overrideWith((ref) => api),
  favoritesStoreProvider.overrideWith((ref) => favorites ?? InMemoryFavoritesStore()),
  browseHistoryStoreProvider.overrideWith((ref) => history ?? RecordingBrowseHistoryStore()),
  downloadManagerProvider.overrideWith(() => downloads ?? FakeDownloadManager()),
  libraryEntriesProvider.overrideWith((ref) async => libraryEntries),
];

/// 未配置 API Key 的默认翻译供应商（不会触发翻译请求）。
Override unconfiguredTranslationProviders() =>
    translationProvidersProvider.overrideWithBuild(
      (ref, _) => <TranslationProviderConfig>[TranslationProviderConfig.deepSeek()],
    );

/// 已配置的翻译供应商。
Override configuredTranslationProviders() =>
    translationProvidersProvider.overrideWithBuild(
      (ref, _) => <TranslationProviderConfig>[configuredTranslationProvider()],
    );

/// Release 校验值覆盖：按资产名返回预期 SHA-256。
Override checksumsFor(ReleaseInfo release, Map<String, String> checksums) =>
    releaseChecksumsProvider(release).overrideWith((ref) async => checksums);

/// 更新检测覆盖。
Override updateCheckFor(String owner, String repo, String currentTag, ReleaseInfo? latest) =>
    updateCheckProvider(owner, repo, currentTag).overrideWith(
      (ref) async => UpdateCheckResult(
        owner: owner,
        repo: repo,
        currentTag: currentTag,
        latestRelease: latest,
      ),
    );

/// 把页面放进独立的 Navigator，使对话框（showFloatingDialog）在测试中可用。
///
/// 任务 C 的 `buildTestApp` 把 child 放在 PrismApp 的 builder 中、Navigator 之外，
/// 需要弹出对话框的页面要先用它包裹。
Widget wrapInNavigator(Widget page) {
  return Navigator(
    onGenerateRoute: (settings) => PageRouteBuilder<void>(
      settings: settings,
      pageBuilder: (context, animation, secondaryAnimation) => page,
      transitionDuration: Duration.zero,
      reverseTransitionDuration: Duration.zero,
    ),
  );
}
