import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ming_store/core/error/app_exception.dart';
import 'package:ming_store/core/network/gh_proxy.dart';
import 'package:ming_store/shared/l10n/common_strings.dart';
import 'package:ming_store/shared/widgets/app_state_views.dart';
import 'package:ming_store/shared/widgets/dock_bottom_inset.dart';
import 'package:ming_store/shared/widgets/gh_image.dart';
import 'package:prism_ui/prism_ui.dart';

import '../helpers/test_app.dart';

void main() {
  testWidgets('EmptyView 显示文案与可选操作', (tester) async {
    usePhoneWindowSize(tester);
    var pressed = 0;
    await tester.pumpWidget(
      await buildTestApp(
        child: EmptyView(
          message: 'nothing',
          action: TextButton(onPressed: () => pressed++, child: const Text('act')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('nothing'), findsOneWidget);
    await tester.tap(find.text('act'));
    expect(pressed, 1);
  });

  testWidgets('EmptyView 无文案时使用通用提示', (tester) async {
    usePhoneWindowSize(tester);
    await tester.pumpWidget(await buildTestApp(child: const EmptyView()));
    await tester.pumpAndSettle();
    expect(find.text(CommonStrings.noData), findsOneWidget);
  });

  testWidgets('ErrorView 显示用户可读文案与重试按钮', (tester) async {
    usePhoneWindowSize(tester);
    var retries = 0;
    await tester.pumpWidget(
      await buildTestApp(
        child: ErrorView(
          error: const NetworkException(),
          onRetry: () => retries++,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('网络连接失败，请检查网络后重试'), findsOneWidget);
    expect(find.text(CommonStrings.retry), findsOneWidget);
    await tester.tap(find.text(CommonStrings.retry));
    expect(retries, 1);
  });

  test('速率限制与未知异常的文案', () {
    final reset = DateTime.now().add(const Duration(seconds: 90));
    final message = ErrorView.messageOf(RateLimitException(resetAt: reset));
    expect(message, contains('秒后恢复'));
    expect(ErrorView.messageOf(Exception('boom')), '发生未知错误，请稍后重试');
    expect(ErrorView.messageOf(const StorageException()), '本地存储读写失败');
  });

  testWidgets('LoadingView 渲染加载指示器', (tester) async {
    usePhoneWindowSize(tester);
    await tester.pumpWidget(await buildTestApp(child: const LoadingView()));
    await tester.pump();
    expect(find.byType(ActivityIndicator), findsOneWidget);
    expect(find.byType(LoadingView), findsOneWidget);
  });

  testWidgets('DockBottomInset 为导航栏预留底部空间', (tester) async {
    usePhoneWindowSize(tester);
    await tester.pumpWidget(
      await buildTestApp(
        child: DockBottomInset(
          child: Builder(
            builder: (context) {
              final inset = NavigationDock.insetOf(context);
              return Column(
                children: <Widget>[
                  const Text('content'),
                  Text('inset:${(inset + 8).toStringAsFixed(1)}'),
                ],
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final padding = tester.widget<Padding>(
      find.descendant(of: find.byType(DockBottomInset), matching: find.byType(Padding)).first,
    );
    final context = tester.element(find.byType(DockBottomInset));
    expect(padding.padding, EdgeInsets.only(bottom: NavigationDock.insetOf(context) + 8));
    expect(DockBottomInset.insetOf(context), greaterThanOrEqualTo(83));
  });

  testWidgets('GhImage 空地址直接显示占位，非空地址按设置包装 gh-proxy', (tester) async {
    usePhoneWindowSize(tester);
    late String resolved;
    await tester.pumpWidget(
      await buildTestApp(
        child: Builder(
          builder: (context) {
            resolved = GhImage.resolveUrl(context, 'https://github.com/o/r/raw/main/a.png');
            // 放在 Center（宽松约束）下，模拟 Row/Column 中的真实使用方式。
            return const Center(child: GhImage(url: '', width: 40, height: 40));
          },
        ),
      ),
    );
    expect(resolved, '${GhProxy.prefix}https://github.com/o/r/raw/main/a.png');
    expect(find.byType(CachedNetworkImage), findsNothing);
    expect(tester.getSize(find.byType(GhImage)), const Size(40, 40));
  });
}
