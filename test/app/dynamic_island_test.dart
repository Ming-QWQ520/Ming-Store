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
    expect(tester.widget<AnimatedOpacity>(_opacity()).opacity, 1);

    // 任务列表变为已完成：动画开始后透明度逐渐降低并最终为 0。
    await tester.pumpWidget(
      await buildTestApp(
        child: const Center(child: DynamicIsland()),
        overrides: [
          downloadManagerProvider.overrideWithBuild(
            (ref, _) => DownloadManagerState(tasks: [_runningTask().copyWith(status: DownloadStatus.completed, progress: 1)]),
          ),
        ],
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final mid = tester.widget<AnimatedOpacity>(_opacity()).opacity;
    await tester.pumpAndSettle();
    expect(mid, inInclusiveRange(0, 1));
    expect(mid, lessThan(1));
    expect(tester.widget<AnimatedOpacity>(_opacity()).opacity, 0);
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
    expect(router.routerDelegate.currentConfiguration.uri.path, RoutePaths.downloads);
  });
}
