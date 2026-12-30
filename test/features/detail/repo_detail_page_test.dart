import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ming_store/core/download/l10n/update_strings.dart';
import 'package:ming_store/core/download/update_confirm_dialog.dart';
import 'package:ming_store/core/translation/translation_models.dart';
import 'package:ming_store/core/translation/translation_provider.dart';
import 'package:ming_store/features/detail/l10n/detail_strings.dart';
import 'package:ming_store/features/detail/presentation/repo_detail_page.dart';
import 'package:ming_store/features/detail/presentation/widgets/detail_tab_bar.dart';
import 'package:ming_store/core/database/library_models.dart';
import 'package:ming_store/shared/widgets/markdown_view.dart';

import '../../helpers/test_app.dart';
import '../fake_github_api.dart';
import '../test_support.dart';

/// 推进固定时长，避免 pumpAndSettle 被无限动画（加载指示器等）卡住。
Future<void> advance(WidgetTester tester, [int frames = 6]) async {
  for (var index = 0; index < frames; index++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  late FakeGitHubApi api;

  setUp(() {
    api = FakeGitHubApi();
  });

  Future<void> pumpDetail(
    WidgetTester tester, {
    List<Override> overrides = const <Override>[],
    bool configuredTranslation = false,
    FakeDownloadManager? downloads,
    List<LibraryEntry> libraryEntries = const <LibraryEntry>[],
    RecordingBrowseHistoryStore? history,
    String owner = 'ming',
    String repo = 'store',
  }) async {
    usePhoneWindowSize(tester);
    await tester.pumpWidget(
      await buildTestApp(
        // 对话框（资产选择、更新确认）需要页面位于 Navigator 之内。
        child: wrapInNavigator(RepoDetailPage(owner: owner, repo: repo)),
        overrides: <Override>[
          ...commonOverrides(
            api,
            downloads: downloads,
            libraryEntries: libraryEntries,
            history: history,
          ),
          configuredTranslation
              ? configuredTranslationProviders()
              : unconfiguredTranslationProviders(),
          ...overrides,
        ],
      ),
    );
    await advance(tester);
  }

  /// 点击底部 Tab 并等待切换动画结束。
  Future<void> selectTab(WidgetTester tester, DetailTab tab) async {
    await tester.tap(find.byKey(ValueKey<String>('detail-tab-${tab.name}')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
  }

  testWidgets('渲染头部信息：仓库主、全名、简介、标签、统计与分支', (tester) async {
    await pumpDetail(tester);

    expect(find.byKey(const ValueKey<String>('detail-title')), findsOneWidget);
    expect(find.text('ming/store'), findsWidgets);
    expect(find.text('ming'), findsOneWidget);
    expect(find.text(DetailStrings.user), findsOneWidget);
    expect(find.text('A store'), findsOneWidget);
    expect(find.text('flutter'), findsOneWidget);
    expect(find.text('store'), findsWidgets);
    expect(find.byKey(const ValueKey<String>('branch-chip')), findsOneWidget);
    expect(find.text('main'), findsWidgets);
    expect(find.text('README'), findsWidgets);
    expect(find.byKey(const ValueKey<String>('download-button')), findsOneWidget);
  });

  testWidgets('Tab 切换显示对应内容且不重复请求', (tester) async {
    await pumpDetail(tester);
    expect(api.count('getReadme'), 1);

    await selectTab(tester, DetailTab.code);
    expect(api.count('listContents'), 1);
    expect(find.text('lib'), findsOneWidget);
    expect(find.text('README.md'), findsOneWidget);

    await selectTab(tester, DetailTab.commits);
    expect(api.count('listCommits'), 1);
    expect(find.text('Commit 0'), findsOneWidget);

    // 来回切换：README / 代码 / 提交均已保活，不再请求。
    await selectTab(tester, DetailTab.readme);
    await selectTab(tester, DetailTab.code);
    await selectTab(tester, DetailTab.commits);
    expect(api.count('getReadme'), 1);
    expect(api.count('listContents'), 1);
    expect(api.count('listCommits'), 1);

    await selectTab(tester, DetailTab.issues);
    expect(api.count('listIssues'), 2);
    expect(find.byKey(const ValueKey<String>('issues-open')), findsOneWidget);
    expect(find.text(DetailStrings.openCount), findsOneWidget);
  });

  testWidgets('切换分支后代码 Tab 使用新分支', (tester) async {
    await pumpDetail(tester);
    await selectTab(tester, DetailTab.code);
    expect(api.contentRefs, <String?>['main']);

    await tester.tap(find.byKey(const ValueKey<String>('branch-chip')));
    await advance(tester, 8);
    expect(find.text('develop'), findsWidgets);

    await tester.tap(find.text('develop').last);
    await advance(tester, 10);

    expect(api.contentRefs, <String?>['main', 'develop']);
    expect(find.text('develop'), findsWidgets);
  });

  testWidgets('原文 / 译文切换不会重复翻译', (tester) async {
    var translations = 0;
    await pumpDetail(
      tester,
      configuredTranslation: true,
      overrides: <Override>[
        translationProvider(
          TranslationRequest(text: api.readme, providerId: 'deepseek'),
        ).overrideWith((ref) async {
          translations++;
          return '# 译文\n\n你好';
        }),
      ],
    );
    await advance(tester, 4);

    // 默认按设置优先显示译文。
    expect(find.byKey(const ValueKey<String>('readme-translated')), findsOneWidget);
    expect(find.byType(MarkdownView), findsWidgets);
    expect(translations, 1);

    await tester.tap(find.text(DetailStrings.showOriginal));
    await tester.pump();
    expect(find.byKey(const ValueKey<String>('readme-original')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('readme-translated')), findsNothing);

    await tester.tap(find.text(DetailStrings.showTranslated));
    await tester.pump();
    expect(find.byKey(const ValueKey<String>('readme-translated')), findsOneWidget);
    expect(translations, 1);
  });

  testWidgets('没有发布版本时提示', (tester) async {
    api.latestRelease = null;
    await pumpDetail(tester);

    await tester.tap(find.byKey(const ValueKey<String>('download-button')));
    await advance(tester, 6);
    expect(find.text(DetailStrings.noRelease), findsOneWidget);
    expect(find.text(UpdateStrings.okButton), findsOneWidget);
  });

  testWidgets('下载：选择资产后带校验值入队', (tester) async {
    final downloads = FakeDownloadManager();
    await pumpDetail(
      tester,
      downloads: downloads,
      overrides: <Override>[
        checksumsFor(api.latestRelease!, const <String, String>{'app.apk': 'abc'}),
      ],
    );

    await tester.tap(find.byKey(const ValueKey<String>('download-button')));
    await advance(tester, 8);
    expect(find.text(DetailStrings.chooseAsset), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('release-asset-app.apk')));
    await advance(tester, 8);

    expect(downloads.enqueued, hasLength(1));
    expect(downloads.enqueued.single.fileName, 'app.apk');
    expect(downloads.enqueued.single.expectedSha256, 'abc');
    expect(downloads.enqueued.single.releaseTag, 'v2.0.0');
    expect(downloads.enqueued.single.isApk, isTrue);
    expect(find.text(DetailStrings.downloadQueued), findsOneWidget);

    // Banner 的自动消失依赖 3.15s 定时器，推进时间以免测试结束时仍有挂起定时器。
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
  });

  testWidgets('本地已有旧版本时显示更新按钮', (tester) async {
    final entry = LibraryEntry(
      id: 'ming__store__app.apk',
      owner: 'ming',
      repo: 'store',
      releaseTag: 'v1.0.0',
      fileName: 'app.apk',
      localPath: '/tmp/app.apk',
      sizeBytes: 1,
      sha256: '',
      downloadedAt: DateTime(2026),
      isApk: true,
      sourceUrl: 'https://github.com/ming/store/releases/download/v1.0.0/app.apk',
    );
    await pumpDetail(
      tester,
      libraryEntries: <LibraryEntry>[entry],
      overrides: <Override>[
        updateCheckFor('ming', 'store', 'v1.0.0', api.latestRelease!),
      ],
    );

    expect(find.byKey(const ValueKey<String>('update-button')), findsOneWidget);
    expect(find.text(DetailStrings.update), findsOneWidget);
  });

  testWidgets('更新：确认弹窗后带校验值入队最新版本', (tester) async {
    final downloads = FakeDownloadManager();
    final entry = LibraryEntry(
      id: 'ming__store__app.apk',
      owner: 'ming',
      repo: 'store',
      releaseTag: 'v1.0.0',
      fileName: 'app.apk',
      localPath: '/tmp/app.apk',
      sizeBytes: 1,
      sha256: '',
      downloadedAt: DateTime(2026),
      isApk: true,
      sourceUrl: 'https://github.com/ming/store/releases/download/v1.0.0/app.apk',
    );
    await pumpDetail(
      tester,
      downloads: downloads,
      libraryEntries: <LibraryEntry>[entry],
      overrides: <Override>[
        updateCheckFor('ming', 'store', 'v1.0.0', api.latestRelease!),
        checksumsFor(api.latestRelease!, const <String, String>{'app.apk': 'abc'}),
      ],
    );

    await tester.tap(find.byKey(const ValueKey<String>('update-button')));
    await advance(tester, 8);
    expect(find.byType(UpdateConfirmDialog), findsOneWidget);
    expect(downloads.enqueued, isEmpty);

    // 底栏的「更新」按钮文案相同，只在对话框内查找确认按钮。
    await tester.tap(
      find.descendant(
        of: find.byType(UpdateConfirmDialog),
        matching: find.text(UpdateStrings.confirmButton),
      ),
    );
    await advance(tester, 8);

    expect(find.byType(UpdateConfirmDialog), findsNothing);
    expect(downloads.enqueued, hasLength(1));
    expect(downloads.enqueued.single.fileName, 'app.apk');
    expect(downloads.enqueued.single.expectedSha256, 'abc');
    expect(downloads.enqueued.single.releaseTag, 'v2.0.0');
    expect(downloads.enqueued.single.isApk, isTrue);
  });

  testWidgets('进入页面记录浏览历史', (tester) async {
    final history = RecordingBrowseHistoryStore();
    await pumpDetail(tester, history: history);
    expect(history.recorded, <String>['ming/store']);
  });
}
