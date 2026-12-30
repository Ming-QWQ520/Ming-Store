import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:prism_ui/prism_ui.dart';

/// 根 Navigator 的首个页面（承载 [AppShell]）。
///
/// 使用 prism_ui 的 [HomeRoute]：页面自身不绘制底色（由外壳的 Surface 负责），
/// 其上推入的卡片路由会通过委托过渡让它后退缩小，与 FlClash 的首页一致。
class ShellPage extends Page<void> {
  const ShellPage({required this.child, super.key, super.name});

  final Widget child;

  @override
  Route<void> createRoute(BuildContext context) => HomeRoute<void>(
    builder: (_) => child,
    settings: this,
  );
}

/// 全屏子页面：复用 prism_ui 的 [CardPageRoute]（iOS 风格推入、边缘拖拽返回）。
class AppCardPage extends Page<void> {
  const AppCardPage({required this.child, super.key, super.name});

  final Widget child;

  @override
  Route<void> createRoute(BuildContext context) => CardPageRoute<void>(
    builder: (_) => child,
    settings: this,
  );
}

/// 按 [GoRouterState] 构造全屏卡片页面。
AppCardPage cardPage(GoRouterState state, Widget child) => AppCardPage(
  key: state.pageKey,
  name: state.name,
  child: child,
);

/// 按 [GoRouterState] 构造分支根页面（不自动画入场动画）。
RootPage<void> branchPage(GoRouterState state, Widget child) =>
    RootPage<void>(key: state.pageKey, name: state.name, child: child);
