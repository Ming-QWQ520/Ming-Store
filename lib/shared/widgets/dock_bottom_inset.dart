import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

/// 为底部悬浮导航栏预留空间的包装。
///
/// 位于 AppShell 内时，Shell 通过 [BottomInsetScope] 下发了导航栏实际占用的高度
/// （含系统安全区），优先使用它；否则退回按当前上下文估算的
/// [NavigationDock.insetOf]。额外再加 8 的呼吸空间。
class DockBottomInset extends StatelessWidget {
  const DockBottomInset({super.key, required this.child});

  final Widget child;

  /// 导航栏需要预留的底部高度（不含额外的呼吸空间）。
  static double insetOf(BuildContext context) => math.max(
    NavigationDock.insetOf(context),
    BottomInsetScope.of(context),
  );

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: insetOf(context) + 8),
      child: child,
    );
  }
}
