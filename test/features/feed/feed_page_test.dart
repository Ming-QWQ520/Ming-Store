import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ming_store/core/error/app_exception.dart';
import 'package:ming_store/core/network/github_api.dart';
import 'package:ming_store/features/feed/l10n/feed_strings.dart';
import 'package:ming_store/features/feed/presentation/feed_page.dart';
import 'package:ming_store/shared/widgets/app_state_views.dart';
import 'package:prism_ui/prism_ui.dart';

import '../../helpers/test_app.dart';
import '../fake_github_api.dart';
import '../test_support.dart';

void main() {
  late FakeGitHubApi api;

  setUp(() {
    api = FakeGitHubApi();
  });

  Future<void> pumpFeed(WidgetTester tester, {List<Override> overrides = const <Override>[]}) async {
    usePhoneWindowSize(tester);
    await tester.pumpWidget(
      await buildTestApp(
        child: const FeedPage(),
        overrides: <Override>[
          ...commonOverrides(api),
          unconfiguredTranslationProviders(),
          ...overrides,
        ],
      ),
    );
    await tester.pump();
  }

  /// 等待分页追加 / 重建完成。
  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
  }

  /// 等待滚动停止：拖动越界后的回弹、惯性滚动都算未停止。
  ///
  /// 列表使用 BouncingScrollPhysics，大幅拖动会越过最大滚动位置再回弹；
  /// 回弹结束前列表末尾的 footer 不在视口及其预加载区内，不会被构建。
  Future<void> settleScroll(WidgetTester tester, Finder scrollable) async {
    final position = tester.state<ScrollableState>(scrollable).position;
    for (var frame = 0; frame < 100 && position.activity is! IdleScrollActivity; frame++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await settle(tester);
  }

  /// 当前树中的全部文本，用作断言失败时的诊断信息。
  String visibleTexts(WidgetTester tester) => tester
      .widgetList<Text>(find.byType(Text))
      .map((text) => text.data ?? text.textSpan?.toPlainText() ?? '')
      .where((text) => text.isNotEmpty)
      .join(' | ');

  testWidgets('首次加载显示骨架屏，完成后渲染卡片', (tester) async {
    final gate = Completer<void>();
    api.gates['listFeedRepositories'] = gate;
    await pumpFeed(tester);

    expect(find.byType(FeedSkeleton), findsOneWidget);
    expect(find.text('ming/app0'), findsNothing);

    gate.complete();
    await settle(tester);

    expect(find.byType(FeedSkeleton), findsNothing);
    expect(find.text('ming/app0'), findsOneWidget);
    expect(api.count('listFeedRepositories'), 1);
    expect(api.calls.single, contains('page=1'));
    expect(find.text(FeedStrings.sortStars), findsOneWidget);
    expect(find.text(FeedStrings.languageAll), findsOneWidget);
    // 语言筛选行是横向 ListView，只构建视口内的 Chip；C++ 靠右，先横向滚动到末尾。
    await tester.drag(find.byType(ListView), const Offset(-600, 0));
    await settle(tester);
    expect(find.text(FeedStrings.languageCpp), findsOneWidget);

    // 每页条数来自设置（默认 15）：第一页的最后一条是 ming/app14。
    // SliverList 按需构建，第 15 条在首屏与预加载区之外，直接查找会找不到，
    // 需要先滚动到它（滚动到末尾会顺带触发第二页请求，因此调用次数的断言放在滚动之前）。
    await tester.scrollUntilVisible(
      find.text('ming/app14'),
      300,
      scrollable: find
          .descendant(
            of: find.byType(CustomScrollView).first,
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await settle(tester);
    expect(find.text('ming/app14'), findsOneWidget);
  });

  testWidgets('加载失败显示错误与重试，重试后恢复', (tester) async {
    api.failures['listFeedRepositories'] = const NetworkException();
    await pumpFeed(tester);
    await settle(tester);

    expect(find.byType(ErrorView), findsOneWidget);
    expect(find.text('ming/app0'), findsNothing);

    api.failures.clear();
    // ErrorView 的重试按钮由任务 C 提供，这里按按钮类型查找。
    final retry = find.descendant(
      of: find.byType(ErrorView),
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is TextButton ||
            widget is FilledButton ||
            widget is OutlinedButton,
      ),
    );
    expect(retry, findsWidgets);
    await tester.tap(retry.first, warnIfMissed: false);
    await settle(tester);

    expect(find.byType(ErrorView), findsNothing);
    expect(find.text('ming/app0'), findsOneWidget);
    expect(api.count('listFeedRepositories'), 2);
  });

  testWidgets('滚动到底部自动加载下一页直到没有更多', (tester) async {
    await pumpFeed(tester);
    await settle(tester);
    expect(api.count('listFeedRepositories'), 1);

    final scrollable = find
        .descendant(
          of: find.byType(CustomScrollView).first,
          matching: find.byType(Scrollable),
        )
        .first;

    await tester.drag(scrollable, const Offset(0, -6000));
    await settleScroll(tester, scrollable);
    expect(api.count('listFeedRepositories'), 2);
    expect(api.calls.last, contains('page=2'));

    await tester.drag(scrollable, const Offset(0, -6000));
    await settleScroll(tester, scrollable);
    expect(api.count('listFeedRepositories'), 3);
    expect(api.calls.last, contains('page=3'));

    // 36 条全部加载完，不再请求。
    await tester.drag(scrollable, const Offset(0, -6000));
    await settleScroll(tester, scrollable);
    expect(api.count('listFeedRepositories'), 3);

    // 回弹结束后列表停在最大滚动位置，末尾的 footer 与最后一张卡片都在视口内
    // （SliverList 只构建视口及其预加载区内的子项）；若仍未出现则小幅滚动并等待停止。
    for (var attempt = 0;
        attempt < 10 && find.text(FeedStrings.noMore).evaluate().isEmpty;
        attempt++) {
      await tester.drag(scrollable, const Offset(0, -300));
      await settleScroll(tester, scrollable);
    }
    expect(find.text(FeedStrings.noMore), findsOneWidget, reason: visibleTexts(tester));
    expect(find.text('ming/app35'), findsOneWidget, reason: visibleTexts(tester));
  });

  testWidgets('刷新失败时保留已有列表并提示', (tester) async {
    await pumpFeed(tester);
    await settle(tester);
    expect(find.text('ming/app0'), findsOneWidget);

    api.failures['listFeedRepositories'] = const NetworkException();
    await tester.tap(find.text(FeedStrings.sortUpdated));
    await settle(tester);

    expect(api.count('listFeedRepositories'), 2);
    expect(find.byType(ErrorView), findsNothing);
    expect(find.text('ming/app0'), findsOneWidget);
    // 横幅在错误态构建完成后的下一帧才入队显示，再推进两帧。
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text(FeedStrings.refreshFailed), findsOneWidget);

    // Banner 的自动消失依赖 3.15s 定时器，推进时间以免测试结束时仍有挂起定时器。
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
  });

  testWidgets('切换排序后按新排序重新请求第一页', (tester) async {
    await pumpFeed(tester);
    await settle(tester);
    expect(api.feedSorts, <FeedSort>[FeedSort.stars]);

    await tester.tap(find.text(FeedStrings.sortUpdated));
    await settle(tester);

    expect(api.count('listFeedRepositories'), 2);
    expect(api.feedSorts.last, FeedSort.updated);
    expect(api.calls.last, contains('page=1'));
    expect(find.text('ming/app0'), findsOneWidget);
  });

  testWidgets('切换语言筛选后带语言参数重新请求', (tester) async {
    await pumpFeed(tester);
    await settle(tester);

    await tester.tap(find.text(FeedStrings.languageKotlin));
    await settle(tester);

    expect(api.count('listFeedRepositories'), 2);
    expect(api.feedLanguages.last, 'Kotlin');

    await tester.tap(find.text(FeedStrings.languageAll));
    await settle(tester);
    expect(api.feedLanguages.last, isNull);
  });

  testWidgets('空结果显示空态', (tester) async {
    api.feedRepos.clear();
    await pumpFeed(tester);
    await settle(tester);

    expect(find.byType(EmptyView), findsOneWidget);
    expect(find.text(FeedStrings.empty), findsOneWidget);
  });

  testWidgets('速率限制错误提示剩余重置时间', (tester) async {
    api.failures['listFeedRepositories'] = RateLimitException(
      resetAt: DateTime.now().add(const Duration(minutes: 5)),
      statusCode: 403,
    );
    await pumpFeed(tester);
    await settle(tester);

    expect(find.byType(ErrorView), findsOneWidget);
    // 任务 C 的 ErrorView 会在速率限制文案后附加剩余时间。
    expect(find.textContaining('秒后恢复'), findsOneWidget);
  });
}
