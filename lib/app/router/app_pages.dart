import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:prism_ui/prism_ui.dart';

import 'package:ming_store/app/router/route_paths.dart';

/// 根 Navigator 的首个页面（承载 [AppShell]）。
///
/// 使用 prism_ui 的 [HomeRoute]：页面自身不绘制底色（由外壳的 Surface 负责），
/// 其上推入的卡片路由会通过委托过渡让它后退缩小，与 FlClash 的首页一致。
class ShellPage extends Page<void> {
  const ShellPage({required this.child, super.key, super.name});

  final Widget child;

  @override
  Route<void> createRoute(BuildContext context) {
    // Navigator 对同 key 的 Page 只做原地更新（调用 route 的 _updateSettings 换入新的
    // Page），不会再次调用 createRoute；而 HomeRoute 的 builder 在构造时就固定了。
    // 切换底部分支时 go_router 会用新的 navigationShell 重新生成 ShellPage，因此
    // 必须在构建时从 settings 读取最新的 child，否则 AppShell 永远停留在首个分支。
    late final HomeRoute<void> route;
    route = HomeRoute<void>(
      builder: (_) => (route.settings as ShellPage).child,
      settings: this,
    );
    return route;
  }
}

/// 全屏子页面：复用 prism_ui 的 [CardPageRoute]（iOS 风格推入、边缘拖拽返回）。
class AppCardPage extends Page<void> {
  const AppCardPage({required this.child, super.key, super.name});

  final Widget child;

  @override
  Route<void> createRoute(BuildContext context) {
    // 同 [ShellPage]：路径不变而查询参数（如 ref）变化时 go_router 会原地更新 Page，
    // 这里在构建时读取最新的 child，让页面参数随之刷新。
    late final CardPageRoute<void> route;
    route = CardPageRoute<void>(
      builder: (_) => (route.settings as AppCardPage).child,
      settings: this,
    );
    return route;
  }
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

/// 返回上一页；当前页已是路由栈的第一个页面（例如通过深链直接打开）时回到首页。
///
/// go_router 的 `context.pop()` 在没有可返回的页面时会抛出 GoError，
/// 所有带返回按钮的页面都应经由这里返回。
void popOrGoHome(BuildContext context) {
  if (context.canPop()) {
    context.pop();
  } else {
    context.go(RoutePaths.feed);
  }
}
