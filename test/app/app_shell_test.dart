import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ming_store/app/router/app_pages.dart';
import 'package:ming_store/app/widgets/app_shell.dart';
import 'package:ming_store/shared/l10n/common_strings.dart';
import 'package:ming_store/shared/widgets/dock_bottom_inset.dart';
import 'package:prism_ui/prism_ui.dart';

import '../helpers/test_app.dart';

/// 只含两个分支（占位页面）的路由，用于单独验证 AppShell。
GoRouter _twoBranchRouter() => GoRouter(
  initialLocation: '/a',
  routes: <RouteBase>[
    StatefulShellRoute.indexedStack(
      pageBuilder: (context, state, navigationShell) => ShellPage(
        key: state.pageKey,
        name: state.name,
        child: AppShell(navigationShell: navigationShell),
      ),
      branches: <StatefulShellBranch>[
        StatefulShellBranch(
          routes: <RouteBase>[
            GoRoute(
              path: '/a',
              pageBuilder: (context, state) =>
                  branchPage(state, DockBottomInset(child: const Text('page-a'))),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: <RouteBase>[
            GoRoute(
              path: '/b',
              pageBuilder: (context, state) =>
                  branchPage(state, const Text('page-b')),
            ),
          ],
        ),
      ],
    ),
  ],
);

void main() {
  test('底部导航固定为 5 个目的地，图标与标签一一对应', () {
    expect(AppShell.destinations, hasLength(5));
    expect(
      AppShell.destinations.map((destination) => destination.label),
      <String>[
        CommonStrings.navFeed,
        CommonStrings.navSearch,
        CommonStrings.navDownloads,
        CommonStrings.navLibrary,
        CommonStrings.navSettings,
      ],
    );
    expect(
      AppShell.destinations.map((destination) => destination.glyph).toSet(),
      hasLength(5),
    );
  });

  testWidgets('导航栏显示 5 个目的地，点击可切换分支并保持各分支状态', (tester) async {
    usePhoneWindowSize(tester);
    final router = GoRouter(
      initialLocation: '/a',
      routes: <RouteBase>[
        StatefulShellRoute.indexedStack(
          pageBuilder: (context, state, navigationShell) => ShellPage(
            key: state.pageKey,
            name: state.name,
            child: AppShell(navigationShell: navigationShell),
          ),
          branches: <StatefulShellBranch>[
            StatefulShellBranch(
              routes: <RouteBase>[
                GoRoute(
                  path: '/a',
                  pageBuilder: (context, state) =>
                      branchPage(state, const _CounterPage(label: 'feed-page')),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: <RouteBase>[
                GoRoute(
                  path: '/b',
                  pageBuilder: (context, state) =>
                      branchPage(state, const _CounterPage(label: 'search-page')),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: <RouteBase>[
                GoRoute(
                  path: '/c',
                  pageBuilder: (context, state) =>
                      branchPage(state, const _CounterPage(label: 'downloads-page')),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: <RouteBase>[
                GoRoute(
                  path: '/d',
                  pageBuilder: (context, state) =>
                      branchPage(state, const _CounterPage(label: 'library-page')),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: <RouteBase>[
                GoRoute(
                  path: '/e',
                  pageBuilder: (context, state) =>
                      branchPage(state, const _CounterPage(label: 'settings-page')),
                ),
              ],
            ),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(await buildTestApp(child: Router.withConfig(config: router)));
    await tester.pumpAndSettle();

    expect(find.byType(NavigationDock), findsOneWidget);
    for (final label in <String>[
      CommonStrings.navFeed,
      CommonStrings.navSearch,
      CommonStrings.navDownloads,
      CommonStrings.navLibrary,
      CommonStrings.navSettings,
    ]) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.text('feed-page'), findsOneWidget);

    // 分支内状态：点击计数后切换分支再回来，状态应保留。
    await tester.tap(find.text('count-0'));
    await tester.pumpAndSettle();
    expect(find.text('count-1'), findsOneWidget);

    await tester.tap(find.text(CommonStrings.navDownloads));
    await tester.pumpAndSettle();
    expect(find.text('downloads-page'), findsOneWidget);
    expect(find.text('feed-page'), findsNothing);
    expect(tester.widget<NavigationDock>(find.byType(NavigationDock)).selectedIndex, 2);

    // 再次点击当前分支：保持在当前分支，选中项不变。
    await tester.tap(find.text(CommonStrings.navDownloads));
    await tester.pumpAndSettle();
    expect(tester.widget<NavigationDock>(find.byType(NavigationDock)).selectedIndex, 2);

    await tester.tap(find.text(CommonStrings.navFeed));
    await tester.pumpAndSettle();
    final dock = tester.widget<NavigationDock>(find.byType(NavigationDock));
    expect(dock.selectedIndex, 0);
    expect(find.text('feed-page'), findsOneWidget);
    expect(find.text('count-1'), findsOneWidget);

    await tester.tap(find.text(CommonStrings.navSettings));
    await tester.pumpAndSettle();
    expect(find.text('settings-page'), findsOneWidget);
    expect(tester.widget<NavigationDock>(find.byType(NavigationDock)).selectedIndex, 4);
  });

  testWidgets('Shell 内页面通过 DockBottomInset 为导航栏预留底部空间', (tester) async {
    usePhoneWindowSize(tester);
    final router = _twoBranchRouter();
    addTearDown(router.dispose);
    await tester.pumpWidget(await buildTestApp(child: Router.withConfig(config: router)));
    await tester.pumpAndSettle();

    final context = tester.element(find.byType(AppShell));
    expect(NavigationDock.insetOf(context), greaterThan(62));
    // 页面区域已移除底部安全区，页面内计算的预留高度与 Shell 下发的一致。
    expect(BottomInsetScope.of(tester.element(find.text('page-a'))), NavigationDock.insetOf(context));
  });
}

/// 带内部计数的占位页：用于验证分支状态在切换后仍被保留。
class _CounterPage extends StatefulWidget {
  const _CounterPage({required this.label});

  final String label;

  @override
  State<_CounterPage> createState() => _CounterPageState();
}

class _CounterPageState extends State<_CounterPage> {
  int count = 0;

  @override
  Widget build(BuildContext context) {
    return Surface(
      color: SurfaceLevel.page.colorOf(context.colorScheme),
      child: Column(
        children: <Widget>[
          Text(widget.label),
          TextButton(
            onPressed: () => setState(() => count++),
            child: Text('count-$count'),
          ),
        ],
      ),
    );
  }
}
