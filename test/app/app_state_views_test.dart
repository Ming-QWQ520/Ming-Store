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

  testWidgets('DockBottomInset 让子树读到导航栏占用高度，且不压缩子组件', (tester) async {
    usePhoneWindowSize(tester);
    late double bodyInset;
    late double bodyHeight;
    await tester.pumpWidget(
      await buildTestApp(
        child: DockBottomInset(
          child: LayoutBuilder(
            builder: (context, constraints) {
              bodyInset = context.bottomInset;
              bodyHeight = constraints.maxHeight;
              return const Text('content');
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final context = tester.element(find.byType(DockBottomInset));
    // 子树内读到的底部留白 = 导航栏高度 + 边距（测试窗口没有系统底部安全区）。
    expect(bodyInset, NavigationDock.insetOf(context));
    expect(bodyInset, greaterThanOrEqualTo(83));
    expect(DockBottomInset.insetOf(context), bodyInset);
    // 视口不被压缩：子组件仍占满窗口高度，内容可以从导航栏下方滚过。
    expect(bodyHeight, 900);
    expect(find.text('content'), findsOneWidget);
  });

  testWidgets('DockBottomInset 位于已下发留白的 Shell 内时沿用该留白', (tester) async {
    usePhoneWindowSize(tester);
    late double bodyInset;
    await tester.pumpWidget(
      await buildTestApp(
        child: BottomInsetScope(
          inset: 120,
          child: DockBottomInset(
            child: Builder(
              builder: (context) {
                bodyInset = context.bottomInset;
                return const Text('content');
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Shell 下发的留白（可能还包含底部操作栏）更大，不应被导航栏估算值覆盖。
    expect(bodyInset, 120);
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
