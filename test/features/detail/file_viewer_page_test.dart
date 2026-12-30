import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ming_store/core/error/app_exception.dart';
import 'package:ming_store/features/detail/l10n/detail_strings.dart';
import 'package:ming_store/features/detail/presentation/file_viewer_page.dart';
import 'package:ming_store/shared/widgets/app_state_views.dart';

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

  testWidgets('文本文件按语言高亮预览', (tester) async {
    await pumpPage(tester, const FileViewerPage(owner: 'ming', repo: 'store', path: 'lib/main.dart', ref: 'main'));

    expect(api.count('readFileText'), 1);
    expect(find.byKey(const ValueKey<String>('file-code')), findsOneWidget);
    expect(find.textContaining('void main()', findRichText: true), findsOneWidget);
    expect(find.text(DetailStrings.binaryFile), findsNothing);
  });

  testWidgets('二进制文件提示不可预览且不请求文本内容', (tester) async {
    await pumpPage(tester, const FileViewerPage(owner: 'ming', repo: 'store', path: 'logo.png'));

    expect(api.count('readFileText'), 0);
    expect(find.text(DetailStrings.binaryFile), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('file-download')), findsOneWidget);
    expect(find.text(DetailStrings.downloadFile), findsWidgets);
  });

  testWidgets('读取失败显示错误与重试', (tester) async {
    api.failures['readFileText'] = const NetworkException();
    await pumpPage(tester, const FileViewerPage(owner: 'ming', repo: 'store', path: 'lib/main.dart'));

    expect(find.byType(ErrorView), findsOneWidget);
  });
}
