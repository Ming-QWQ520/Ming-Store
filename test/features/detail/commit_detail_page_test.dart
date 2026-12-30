import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ming_store/features/detail/l10n/detail_strings.dart';
import 'package:ming_store/features/detail/presentation/commit_detail_page.dart';
import 'package:ming_store/features/detail/presentation/widgets/diff_view.dart';

import 'package:ming_store/test/helpers/test_app.dart';
import 'package:ming_store/test/features/fake_github_api.dart';
import 'package:ming_store/test/features/test_support.dart';

/// 推进几帧等待异步数据。
Future<void> settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

void main() {
  late FakeGitHubApi api;

  setUp(() {
    api = FakeGitHubApi();
  });

  Future<void> pumpPage(WidgetTester tester, Widget page) async {
    usePhoneWindowSize(tester);
    await tester.pumpWidget(
      await buildTestApp(child: page, overrides: commonOverrides(api)),
    );
    await settle(tester);
  }

  testWidgets('渲染提交信息、统计与文件变更', (tester) async {
    await pumpPage(tester, const CommitDetailPage(owner: 'ming', repo: 'store', sha: 'sha000'));

    expect(api.count('getCommit'), 1);
    expect(find.byKey(const ValueKey<String>('commit-sha')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('commit-title')), findsOneWidget);
    expect(find.text('lib/main.dart'), findsOneWidget);
    expect(find.text('logo.png'), findsOneWidget);
    expect(find.text('+3'), findsNWidgets(2));
    expect(find.text('-1'), findsNWidgets(2));
    // 二进制文件没有 patch，只显示提示。
    expect(find.text(DetailStrings.binaryFileHint), findsOneWidget);
    expect(find.byType(DiffView), findsNothing);
  });

  testWidgets('展开文件后按行渲染 +/- 差异', (tester) async {
    await pumpPage(tester, const CommitDetailPage(owner: 'ming', repo: 'store', sha: 'sha000'));

    await tester.tap(find.byKey(const ValueKey<String>('commit-file-toggle-lib/main.dart')));
    await tester.pump();

    expect(find.byType(DiffView), findsOneWidget);
    // 补丁共 7 行：1 个 hunk 头 + 1 行删除 + 3 行新增 + 2 行上下文。
    expect(find.byType(DiffLineView), findsNWidgets(7));
    expect(find.text('+'), findsNWidgets(3));
    expect(find.text('-'), findsOneWidget);
    expect(find.text('  print(1);'), findsOneWidget);
    expect(find.text('  print(0);'), findsOneWidget);
  });

  testWidgets('文件变更为空时显示空态', (tester) async {
    await pumpPage(tester, const CommitDetailPage(owner: 'ming', repo: 'store', sha: 'unknown'));

    expect(find.text(DetailStrings.noChanges), findsOneWidget);
  });
}
