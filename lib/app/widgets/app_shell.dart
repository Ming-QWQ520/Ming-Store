import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:prism_ui/prism_ui.dart';

import 'package:ming_store/shared/l10n/common_strings.dart';
import 'package:ming_store/app/theme/app_glyphs.dart';

/// 应用外壳：各分支页面铺满底层，悬浮液态玻璃导航栏叠在内容之上。
///
/// 完全参照 FlClash 的 `home.dart`：
/// - 页面内容本身不留底部空白，而是通过 [BottomInsetScope] 得知导航栏占用的高度
///   （`context.bottomInset` / `DockBottomInset`）；
/// - 导航栏使用 [NavigationDock]，液态玻璃开关由 `LiquidGlassScope` 决定。
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  /// 底部导航的 5 个目的地。
  static const List<NavigationDockDestination> destinations =
      <NavigationDockDestination>[
        NavigationDockDestination(glyph: AppGlyphs.feed, label: CommonStrings.navFeed),
        NavigationDockDestination(glyph: AppGlyphs.search, label: CommonStrings.navSearch),
        NavigationDockDestination(glyph: AppGlyphs.download, label: CommonStrings.navDownloads),
        NavigationDockDestination(glyph: AppGlyphs.library, label: CommonStrings.navLibrary),
        NavigationDockDestination(glyph: AppGlyphs.settings, label: CommonStrings.navSettings),
      ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colorScheme = Theme.of(context).colorScheme;
    // 在移除底部安全区之前计算，保证与导航栏实际占用一致。
    final dockInset = NavigationDock.insetOf(context);
    return Surface(
      color: SurfaceLevel.page.colorOf(colorScheme),
      child: Stack(
        children: <Widget>[
          Positioned.fill(
            child: FocusTraversalGroup(
              policy: PageTraversalPolicy(),
              child: BottomInsetScope(
                inset: dockInset,
                child: _BodyPadding(child: navigationShell),
              ),
            ),
          ),
          PositionedDirectional(
            start: 0,
            end: 0,
            bottom: 0,
            child: BarItemPresence.held(
              child: _NavigationPadding(
                child: NavigationDock(
                  destinations: destinations,
                  selectedIndex: navigationShell.currentIndex,
                  onSelected: (index) => navigationShell.goBranch(
                    index,
                    initialLocation: index == navigationShell.currentIndex,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 页面区域：左右与底部的系统留白由导航栏一侧统一处理。
class _BodyPadding extends StatelessWidget {
  const _BodyPadding({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return MediaQuery.removePadding(
      context: context,
      removeTop: false,
      removeBottom: true,
      removeLeft: true,
      removeRight: true,
      child: child,
    );
  }
}

/// 导航栏区域：只保留底部安全区留白（导航栏自身据此上浮）。
class _NavigationPadding extends StatelessWidget {
  const _NavigationPadding({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return MediaQuery.removePadding(
      context: context,
      removeTop: true,
      removeBottom: false,
      removeLeft: true,
      removeRight: true,
      child: child,
    );
  }
}
