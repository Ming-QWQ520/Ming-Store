import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ming_store/features/detail/l10n/detail_strings.dart';
import 'package:ming_store/features/detail/presentation/code_browser_page.dart';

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

  testWidgets('显示当前分支目录内容与面包屑', (tester) async {
    await pumpPage(tester, const CodeBrowserPage(owner: 'ming', repo: 'store', path: 'lib', ref: 'develop'));

    expect(api.count('listContents'), 1);
    expect(api.contentRefs, <String?>['develop']);
    expect(find.byKey(const ValueKey<String>('breadcrumb-root')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('breadcrumb-lib')), findsOneWidget);
    expect(find.text('main.dart'), findsOneWidget);
  });

  testWidgets('根目录目录优先并跳转子目录', (tester) async {
    await pumpPage(tester, const CodeBrowserPage(owner: 'ming', repo: 'store'));

    expect(find.text('lib'), findsOneWidget);
    expect(find.text('README.md'), findsOneWidget);
    final libY = tester.getTopLeft(find.text('lib')).dy;
    final readmeY = tester.getTopLeft(find.text('README.md')).dy;
    expect(libY, lessThan(readmeY));
    expect(api.contentRefs, <String?>[null]);
  });

  testWidgets('空目录显示空态', (tester) async {
    await pumpPage(tester, const CodeBrowserPage(owner: 'ming', repo: 'store', path: 'assets'));

    expect(find.text(DetailStrings.noFiles), findsOneWidget);
  });
}
