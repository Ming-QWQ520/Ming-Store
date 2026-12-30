import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

/// 为底部悬浮导航栏预留空间的包装。
///
/// 它本身不压缩子组件，而是保证子树能通过 `context.bottomInset` 读到导航栏
/// 实际占用的高度（含系统底部安全区）：位于 AppShell 内时 Shell 已通过
/// [BottomInsetScope] 下发，直接沿用；否则按当前上下文估算。
/// 页面在滚动内容末尾留出 `context.bottomInset` 的高度即可，这样内容可以从
/// 导航栏下方滚过（与 FlClash 一致），而不是让视口在导航栏上方就截止。
///
/// 注意不要再用 Padding 包裹滚动视图来预留空间：prism_ui 的 `SectionsView`
/// 等组件会自行加上 `context.bottomInset`，重复预留会让列表末尾出现大段空白。
class DockBottomInset extends StatelessWidget {
  const DockBottomInset({super.key, required this.child});

  final Widget child;

  /// 导航栏需要预留的底部高度（含系统底部安全区）。
  static double insetOf(BuildContext context) => math.max(
    NavigationDock.insetOf(context),
    BottomInsetScope.of(context),
  );

  @override
  Widget build(BuildContext context) {
    final provided = BottomInsetScope.of(context);
    // `context.bottomInset` 会在 scope 之上再叠加系统底部安全区，
    // 这里只下发导航栏自身的高度，避免安全区被重复计算。
    final estimated =
        NavigationDock.insetOf(context) - MediaQuery.paddingOf(context).bottom;
    if (provided >= estimated) {
      return child;
    }
    return BottomInsetScope(inset: estimated, child: child);
  }
}
