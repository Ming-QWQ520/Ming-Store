import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ming_store/features/feed/l10n/feed_strings.dart';
import 'package:ming_store/features/search/l10n/search_strings.dart';
import 'package:ming_store/features/search/presentation/search_page.dart';

import 'package:ming_store/test/helpers/test_app.dart';
import 'package:ming_store/test/features/fake_github_api.dart';
import 'package:ming_store/test/features/test_support.dart';

void main() {
  late FakeGitHubApi api;

  setUp(() {
    api = FakeGitHubApi();
  });

  Future<void> pumpSearch(WidgetTester tester) async {
    usePhoneWindowSize(tester);
    await tester.pumpWidget(
      await buildTestApp(
        child: const SearchPage(),
        overrides: <Override>[
          ...commonOverrides(api),
          unconfiguredTranslationProviders(),
        ],
      ),
    );
    await tester.pump();
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
  }

  testWidgets('未输入关键词时显示空闲提示且不请求', (tester) async {
    await pumpSearch(tester);
    await settle(tester);

    expect(find.text(SearchStrings.idle), findsOneWidget);
    expect(api.count('searchRepositories'), 0);
  });

  testWidgets('输入后 400ms 才请求一次（防抖）', (tester) async {
    await pumpSearch(tester);

    await tester.enterText(find.byType(EditableText), 'fl');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.enterText(find.byType(EditableText), 'flu');
    await tester.pump(const Duration(milliseconds: 300));
    // 距最后一次输入仅 300ms，不应发起请求。
    expect(api.count('searchRepositories'), 0);

    await tester.pump(const Duration(milliseconds: 150));
    expect(api.count('searchRepositories'), 1);
    expect(api.calls.single, contains('query=flu'));

    await settle(tester);
    expect(find.text('ming/app0'), findsOneWidget);
    expect(find.text(SearchStrings.idle), findsNothing);
  });

  testWidgets('筛选变化立即重新请求', (tester) async {
    await pumpSearch(tester);
    await tester.enterText(find.byType(EditableText), 'store');
    await tester.pump(const Duration(milliseconds: 500));
    await settle(tester);
    expect(api.count('searchRepositories'), 1);

    await tester.tap(find.text(SearchStrings.starsOver100));
    await settle(tester);
    expect(api.count('searchRepositories'), 2);
    expect(api.calls.last, contains('minStars=100'));

    await tester.tap(find.text(SearchStrings.updatedWeek));
    await settle(tester);
    expect(api.count('searchRepositories'), 3);
    expect(api.calls.last, contains('pushedAfter=true'));

    // 卡片里也会出现语言名，取筛选条中的第一个。
    await tester.tap(find.text(FeedStrings.languageDart).first);
    await settle(tester);
    expect(api.count('searchRepositories'), 4);
    expect(api.calls.last, contains('language=Dart'));

    await tester.tap(find.text(SearchStrings.sortStars));
    await settle(tester);
    expect(api.count('searchRepositories'), 5);
    expect(api.calls.last, contains('sort=stars'));
  });

  testWidgets('提交搜索立即请求；清空关键词回到空闲态', (tester) async {
    await pumpSearch(tester);
    await tester.enterText(find.byType(EditableText), 'x');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await settle(tester);
    expect(api.count('searchRepositories'), 1);

    await tester.enterText(find.byType(EditableText), '');
    await tester.pump(const Duration(milliseconds: 500));
    await settle(tester);
    expect(find.text(SearchStrings.idle), findsOneWidget);
    expect(api.count('searchRepositories'), 1);
  });
}
