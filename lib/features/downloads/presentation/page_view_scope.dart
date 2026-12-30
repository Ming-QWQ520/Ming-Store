import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

/// 为页面补齐 prism_ui 组件依赖的 [ViewScope]。
///
/// 应用外壳通常在 Navigator 之上提供 [ViewScope]；若上层尚未提供（例如在
/// Widget 测试中单独挂载页面），这里按当前窗口尺寸补一个移动端视图，
/// 避免 [AppBar]、[PrismScaffold] 等组件因缺少作用域而断言失败。
class PageViewScope extends StatelessWidget {
  const PageViewScope({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final hasScope = context.getInheritedWidgetOfExactType<ViewScope>() != null;
    if (hasScope) return child;
    return ViewScope(size: MediaQuery.sizeOf(context), isMobile: true, child: child);
  }
}
