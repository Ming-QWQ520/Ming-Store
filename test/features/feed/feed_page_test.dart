import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ming_store/core/error/app_exception.dart';
import 'package:ming_store/core/network/github_api.dart';
import 'package:ming_store/features/feed/l10n/feed_strings.dart';
import 'package:ming_store/features/feed/presentation/feed_page.dart';
import 'package:ming_store/shared/widgets/app_state_views.dart';
import 'package:prism_ui/prism_ui.dart';

import 'package:ming_store/test/helpers/test_app.dart';
import 'package:ming_store/test/features/fake_github_api.dart';
import 'package:ming_store/test/features/test_support.dart';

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
    expect(find.text('ming/app14'), findsOneWidget);
    // 每页条数来自设置（默认 15）。
    expect(api.count('listFeedRepositories'), 1);
    expect(api.calls.single, contains('page=1'));
    expect(find.text(FeedStrings.sortStars), findsOneWidget);
    expect(find.text(FeedStrings.languageAll), findsOneWidget);
    expect(find.text(FeedStrings.languageCpp), findsOneWidget);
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

    await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -6000));
    await settle(tester);
    expect(api.count('listFeedRepositories'), 2);
    expect(api.calls.last, contains('page=2'));

    await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -6000));
    await settle(tester);
    expect(api.count('listFeedRepositories'), 3);
    expect(api.calls.last, contains('page=3'));

    // 36 条全部加载完，不再请求。
    await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -6000));
    await settle(tester);
    expect(api.count('listFeedRepositories'), 3);
    expect(find.text(FeedStrings.noMore), findsOneWidget);
    expect(find.text('ming/app35'), findsOneWidget);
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
