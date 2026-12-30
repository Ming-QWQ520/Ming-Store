import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ming_store/app/router/app_router.dart';
import 'package:ming_store/app/router/route_paths.dart';
import 'package:ming_store/app/widgets/dynamic_island.dart';
import 'package:ming_store/core/download/download_manager.dart';
import 'package:ming_store/core/download/download_models.dart';
import 'package:ming_store/core/providers/app_settings.dart';
import 'package:ming_store/shared/l10n/common_strings.dart';
import 'package:ming_store/shared/utils/format_utils.dart';

import '../core/download/support/fake_download_manager.dart';
import '../helpers/test_app.dart';

DownloadTaskInfo _runningTask({String id = 'task-1', double progress = 0.45, double speed = 1024 * 1024}) =>
    DownloadTaskInfo(
      id: id,
      owner: 'o',
      repo: 'r',
      url: 'https://github.com/o/r/releases/download/v1/a.apk',
      fileName: 'a.apk',
      releaseTag: 'v1',
      isApk: true,
      status: DownloadStatus.running,
      progress: progress,
      downloadedBytes: 45,
      totalBytes: 100,
      speedBytesPerSecond: speed,
      createdAt: DateTime(2026, 1, 1),
    );

Finder _opacity() => find.descendant(
  of: find.byType(DynamicIsland),
  matching: find.byType(AnimatedOpacity),
);

/// 当前帧实际渲染的透明度：取 [AnimatedOpacity] 自己构建的 [FadeTransition]
/// （子树中最外层的那个），而不是 widget 上记录的目标值。
double _opacityValue(WidgetTester tester) => tester.widget<FadeTransition>(
  find.descendant(of: _opacity(), matching: find.byType(FadeTransition)).first,
).opacity.value;

/// 当前帧实际的位移（相对自身尺寸），取 [AnimatedSlide] 自己构建的 [SlideTransition]。
Offset _slideOffset(WidgetTester tester) => tester.widget<SlideTransition>(
  find.descendant(
    of: find.byType(AnimatedSlide),
    matching: find.byType(SlideTransition),
  ).first,
).position.value;

void main() {
  testWidgets('有活动任务且开关开启时显示进度、速度与任务数', (tester) async {
    usePhoneWindowSize(tester);
    await tester.pumpWidget(
      await buildTestApp(
        child: const Center(child: DynamicIsland()),
        overrides: [
          downloadManagerProvider.overrideWithBuild(
            (ref, _) => DownloadManagerState(tasks: [_runningTask(), _runningTask(id: 'task-2', progress: 0.2)]),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    // 总进度 = (0.45 + 0.2) / 2 = 32.5% → 33%。
    expect(find.text('33%'), findsOneWidget);
    expect(find.text(formatSpeed(2 * 1024 * 1024)), findsOneWidget);
    expect(find.text(CommonStrings.downloadTaskCount(2)), findsOneWidget);
    expect(tester.widget<AnimatedOpacity>(_opacity()).opacity, 1);
    expect(tester.widget<IgnorePointer>(find.descendant(of: find.byType(DynamicIsland), matching: find.byType(IgnorePointer)).first).ignoring, isFalse);
  });

  testWidgets('开关关闭时不显示', (tester) async {
    usePhoneWindowSize(tester);
    await tester.pumpWidget(
      await buildTestApp(
        settings: AppSettings.defaults().copyWith(dynamicIslandEnabled: false),
        child: const Center(child: DynamicIsland()),
        overrides: [
          downloadManagerProvider.overrideWithBuild(
            (ref, _) => DownloadManagerState(tasks: [_runningTask()]),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('45%'), findsOneWidget);
    expect(tester.widget<AnimatedOpacity>(_opacity()).opacity, 0);
    expect(
      tester.widget<IgnorePointer>(find.descendant(of: find.byType(DynamicIsland), matching: find.byType(IgnorePointer)).first).ignoring,
      isTrue,
    );
  });

  testWidgets('没有活动任务时不显示（已完成的任务不算）', (tester) async {
    usePhoneWindowSize(tester);
    final completed = _runningTask().copyWith(status: DownloadStatus.completed, progress: 1);
    await tester.pumpWidget(
      await buildTestApp(
        child: const Center(child: DynamicIsland()),
        overrides: [
          downloadManagerProvider.overrideWithBuild(
            (ref, _) => DownloadManagerState(tasks: [completed]),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.widget<AnimatedOpacity>(_opacity()).opacity, 0);
    expect(
      tester.widget<IgnorePointer>(find.descendant(of: find.byType(DynamicIsland), matching: find.byType(IgnorePointer)).first).ignoring,
      isTrue,
    );
  });

  testWidgets('任务完成后胶囊带动画隐藏', (tester) async {
    usePhoneWindowSize(tester);
    // 用 FakeDownloadManager 直接替换状态：Riverpod 对 overrideWithBuild 的更新
    // 不会重新执行 build，重新 pumpWidget 换一份 override 并不能改变任务状态。
    final manager = FakeDownloadManager(DownloadManagerState(tasks: [_runningTask()]));
    await tester.pumpWidget(
      await buildTestApp(
        child: const Center(child: DynamicIsland()),
        overrides: [downloadManagerProvider.overrideWith((ref) => manager)],
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.widget<AnimatedOpacity>(_opacity()).opacity, 1);
    expect(_opacityValue(tester), 1);

    // 任务完成：目标透明度立即变为 0，但淡出动画从当前帧开始，此刻仍完全可见。
    manager.emit(
      DownloadManagerState(
        tasks: [_runningTask().copyWith(status: DownloadStatus.completed, progress: 1)],
      ),
    );
    await tester.pump();
    expect(tester.widget<AnimatedOpacity>(_opacity()).opacity, 0);
    expect(_opacityValue(tester), 1);

    // 淡出时长 250ms：100ms 时透明度严格介于 0 与 1 之间，动画结束后为 0。
    await tester.pump(const Duration(milliseconds: 100));
    final mid = _opacityValue(tester);
    await tester.pumpAndSettle();
    expect(mid, inInclusiveRange(0, 1));
    expect(mid, lessThan(1));
    expect(mid, greaterThan(0));
    expect(_opacityValue(tester), 0);
    expect(tester.widget<AnimatedOpacity>(_opacity()).opacity, 0);
    // 滑出动画（350ms）同样结束后，胶囊整体移到自身高度的 1.5 倍之上。
    expect(_slideOffset(tester), const Offset(0, -1.5));
  });
  testWidgets('点击胶囊跳转下载页；悬浮在路由树之外时回退到全局路由', (tester) async {
    usePhoneWindowSize(tester);
    // 与 main.dart 相同的布局：Router 与灵动岛是 Stack 的兄弟节点，
    // 且全局 routerProvider 与树中的 Router 是同一个实例（灵动岛不在路由树内，
    // 只能通过 routerProvider 找到它）。
    final router = GoRouter(
      initialLocation: '/feed-home',
      routes: <RouteBase>[
        GoRoute(
          path: '/feed-home',
          pageBuilder: (context, state) =>
              const NoTransitionPage<void>(child: Text('feed-home')),
        ),
        GoRoute(
          path: RoutePaths.downloads,
          pageBuilder: (context, state) =>
              const NoTransitionPage<void>(child: Text('downloads-home')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      await buildTestApp(
        child: Stack(
          children: <Widget>[
            Router.withConfig(config: router),
            const Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Center(child: DynamicIsland()),
            ),
          ],
        ),
        overrides: [
          routerProvider.overrideWith((ref) => router),
          downloadManagerProvider.overrideWithBuild(
            (ref, _) => DownloadManagerState(tasks: [_runningTask()]),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('feed-home'), findsOneWidget);

    await tester.tap(find.text('45%'));
    await tester.pumpAndSettle();
    expect(find.text('downloads-home'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('树中没有任何路由时点击不会抛异常', (tester) async {
    usePhoneWindowSize(tester);
    await tester.pumpWidget(
      await buildTestApp(
        child: const Center(child: DynamicIsland()),
        overrides: [
          downloadManagerProvider.overrideWithBuild(
            (ref, _) => DownloadManagerState(tasks: [_runningTask()]),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('45%'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final container = ProviderScope.containerOf(tester.element(find.byType(DynamicIsland)));
    final router = container.read(routerProvider);
    // 树中没有 Router 时，GoRouter.go 只会更新路由信息提供者；routerDelegate 的
    // currentConfiguration 要等 Router 消费这条信息后才会变化，因此这里检查提供者。
    expect(router.routeInformationProvider.value.uri.path, RoutePaths.downloads);
  });
}
