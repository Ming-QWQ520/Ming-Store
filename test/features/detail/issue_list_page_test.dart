import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ming_store/core/error/app_exception.dart';
import 'package:ming_store/features/detail/l10n/detail_strings.dart';
import 'package:ming_store/features/detail/presentation/issue_list_page.dart';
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

  Future<void> pumpPage(WidgetTester tester) async {
    usePhoneWindowSize(tester);
    await tester.pumpWidget(
      await buildTestApp(
        child: const IssueListPage(owner: 'ming', repo: 'store'),
        overrides: commonOverrides(api),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
  }

  testWidgets('默认按 Open 加载第一页', (tester) async {
    await pumpPage(tester);

    expect(api.count('listIssues'), 1);
    expect(api.calls.single, contains('state=open'));
    expect(api.calls.single, contains('page=1'));
    expect(find.text('Issue 1'), findsOneWidget);
    expect(find.byKey(ValueKey<String>('label-filter')), findsOneWidget);
  });

  testWidgets('切换状态与排序会按新条件重新请求', (tester) async {
    await pumpPage(tester);

    await tester.tap(find.text(DetailStrings.closed));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(api.count('listIssues'), 2);
    expect(api.calls.last, contains('state=closed'));
    expect(find.byType(EmptyView), findsOneWidget);
    expect(find.text(DetailStrings.noIssues), findsOneWidget);

    await tester.tap(find.text(DetailStrings.sortMostCommented));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(api.count('listIssues'), 3);

    // 排序同样是 provider 的参数：Open +「评论最多」是尚未请求过的组合，需要重新请求。
    await tester.tap(find.text(DetailStrings.open));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(api.count('listIssues'), 4);
    expect(api.calls.last, contains('state=open'));
    expect(find.text('Issue 1'), findsOneWidget);

    // 回到最初的组合（Open +「最新」）：之前的结果已保活，不重新请求。
    await tester.tap(find.text(DetailStrings.sortNewest));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(api.count('listIssues'), 4);
    expect(find.text('Issue 1'), findsOneWidget);
  });

  testWidgets('标签输入防抖后带标签请求', (tester) async {
    await pumpPage(tester);

    await tester.enterText(find.byType(EditableText), 'bug');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.enterText(find.byType(EditableText), 'bug,ui');
    await tester.pump(const Duration(milliseconds: 100));
    expect(api.count('listIssues'), 1);

    await tester.pump(const Duration(milliseconds: 300));
    expect(api.count('listIssues'), 2);
    expect(api.calls.last, contains('labels=bug,ui'));
  });

  testWidgets('滚动到底自动加载下一页', (tester) async {
    await pumpPage(tester);
    expect(api.count('listIssues'), 1);

    await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -5000));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(api.count('listIssues'), 2);
    expect(api.calls.last, contains('page=2'));
  });

  testWidgets('加载失败显示错误与重试', (tester) async {
    api.failures['listIssues'] = const NetworkException();
    await pumpPage(tester);

    expect(find.byType(ErrorView), findsOneWidget);
    api.failures.clear();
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
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byType(ErrorView), findsNothing);
    expect(find.text('Issue 1'), findsOneWidget);
  });
}
