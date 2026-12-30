import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ming_store/core/download/l10n/update_strings.dart';
import 'package:ming_store/core/download/update_confirm_dialog.dart';
import 'package:ming_store/core/error/app_exception.dart';
import 'package:ming_store/core/translation/translation_models.dart';
import 'package:ming_store/core/translation/translation_provider.dart';
import 'package:ming_store/features/detail/l10n/detail_strings.dart';
import 'package:ming_store/features/detail/presentation/repo_detail_page.dart';
import 'package:ming_store/features/detail/presentation/tabs/contributors_tab.dart';
import 'package:ming_store/features/detail/presentation/tabs/readme_tab.dart';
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
    final finder = find.byKey(ValueKey<String>('detail-tab-${tab.name}'));
    // Tab 栏可横向滚动，靠后的 Tab 在手机宽度下位于视口之外：先把 Tab 栏滚到该 Tab 可点击。
    final tabBar = find.byType(DetailTabBar);
    final tabScrollable = find
        .descendant(of: tabBar, matching: find.byType(Scrollable))
        .first;
    for (var attempt = 0;
        attempt < 12 && finder.hitTestable().evaluate().isEmpty;
        attempt++) {
      await tester.drag(tabScrollable, const Offset(-120, 0));
      await tester.pump();
    }
    await tester.tap(finder);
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

  testWidgets('切到其他 Tab 再返回时保留原文 / 译文选择与滚动位置', (tester) async {
    var translations = 0;
    // 原文与译文都足够长，才能在内层滚动出非零偏移。
    api.readme = List<String>.generate(
      60,
      (index) => '## 第 $index 节\n\n第 $index 节的内容。',
    ).join('\n\n');
    await pumpDetail(
      tester,
      configuredTranslation: true,
      overrides: <Override>[
        translationProvider(
          TranslationRequest(text: api.readme, providerId: 'deepseek'),
        ).overrideWith((ref) async {
          translations++;
          return '# 译文\n\n${api.readme}';
        }),
      ],
    );
    await advance(tester, 4);
    expect(find.byKey(const ValueKey<String>('readme-translated')), findsOneWidget);

    // 1. 手动切到原文后，离开 README Tab 再回来仍是原文。
    await tester.tap(find.text(DetailStrings.showOriginal));
    await tester.pump();
    expect(find.byKey(const ValueKey<String>('readme-original')), findsOneWidget);
    await selectTab(tester, DetailTab.code);
    await selectTab(tester, DetailTab.readme);
    expect(find.byKey(const ValueKey<String>('readme-original')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('readme-translated')), findsNothing);

    // 2. 切回译文同样保留，且不会重新翻译。
    await tester.tap(find.text(DetailStrings.showTranslated));
    await tester.pump();
    await selectTab(tester, DetailTab.code);
    await selectTab(tester, DetailTab.readme);
    expect(find.byKey(const ValueKey<String>('readme-translated')), findsOneWidget);
    expect(translations, 1);

    // 3. 滚动位置：README 向上滚动一段后切换 Tab 再回来，偏移保持不变。
    final scrollable = find
        .descendant(of: find.byType(ReadmeTab), matching: find.byType(Scrollable))
        .first;
    await tester.drag(find.byType(NestedScrollView), const Offset(0, -1200));
    await advance(tester, 6);
    final offset = tester.state<ScrollableState>(scrollable).position.pixels;
    expect(offset, greaterThan(0));
    await selectTab(tester, DetailTab.code);
    await selectTab(tester, DetailTab.readme);
    expect(tester.state<ScrollableState>(scrollable).position.pixels, offset);
  });

  testWidgets('拉取请求 / 操作 / 贡献者 / 关注者 Tab 按需加载并渲染', (tester) async {
    await pumpDetail(tester);
    // 未访问过的 Tab 不会发起请求。
    expect(api.count('listPulls'), 0);
    expect(api.count('listWorkflowRuns'), 0);
    expect(api.count('listContributors'), 0);

    await selectTab(tester, DetailTab.pulls);
    expect(api.count('listPulls'), 2);
    expect(find.byKey(const ValueKey<String>('pulls-open')), findsOneWidget);
    expect(find.text(DetailStrings.openPulls), findsOneWidget);
    expect(find.text(DetailStrings.viewPulls), findsOneWidget);

    await selectTab(tester, DetailTab.actions);
    expect(api.count('listWorkflowRuns'), 1);
    expect(find.text('Run 0'), findsOneWidget);
    expect(find.text(DetailStrings.runStatusSuccess), findsWidgets);
    expect(find.text(DetailStrings.runStatusFailure), findsWidgets);
    expect(find.text(DetailStrings.viewAllRuns), findsOneWidget);

    await selectTab(tester, DetailTab.contributors);
    expect(api.count('listContributors'), 1);
    expect(find.byKey(const ValueKey<String>('contributor-contributor0')), findsOneWidget);
    // 网格按需构建：“查看更多”位于视口下方，先滚动到底部再断言。
    final viewMore = find.text(DetailStrings.viewMoreContributors);
    for (var attempt = 0; attempt < 12 && viewMore.hitTestable().evaluate().isEmpty; attempt++) {
      await tester.drag(find.byType(CustomScrollView).last, const Offset(0, -300));
      await tester.pump();
    }
    expect(viewMore, findsOneWidget);
    // 首页加载 25 位，Tab 内只取前 20 位（网格懒构建，已构建数量不超过 20）。
    expect(
      find.byType(ContributorCell).evaluate().length,
      lessThanOrEqualTo(ContributorsTab.previewCount),
    );

    await selectTab(tester, DetailTab.watchers);
    expect(find.byKey(const ValueKey<String>('watchers-stars')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('watchers-watch')), findsOneWidget);
    expect(find.text(DetailStrings.viewStargazers), findsOneWidget);

    // 回到访问过的 Tab 不再请求。
    await selectTab(tester, DetailTab.actions);
    expect(api.count('listWorkflowRuns'), 1);
    expect(find.text('Run 0'), findsOneWidget);
  });

  testWidgets('获取发布信息失败时点击下载给出提示', (tester) async {
    api.failures['getLatestRelease'] = const NetworkException();
    await pumpDetail(tester);
    await advance(tester, 4);

    await tester.tap(find.byKey(const ValueKey<String>('download-button')));
    await advance(tester, 4);
    expect(find.textContaining(DetailStrings.releaseLoadFailed), findsOneWidget);
    expect(find.text(DetailStrings.chooseAsset), findsNothing);

    // Banner 的自动消失依赖 3.15s 定时器，推进时间以免测试结束时仍有挂起定时器。
    await tester.pump(const Duration(seconds: 4));
    await advance(tester, 2);
  });

  testWidgets('进入页面记录浏览历史', (tester) async {
    final history = RecordingBrowseHistoryStore();
    await pumpDetail(tester, history: history);
    expect(history.recorded, <String>['ming/store']);
  });
}
