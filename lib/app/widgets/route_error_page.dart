import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import 'package:ming_store/shared/l10n/common_strings.dart';
import 'package:ming_store/app/router/route_paths.dart';
import 'package:ming_store/app/theme/app_glyphs.dart';

/// 路由错误页：友好提示 + 返回首页。
class RouteErrorPage extends StatelessWidget {
  const RouteErrorPage({super.key, this.location});

  /// 无法匹配的路径（仅用于提示，不展示原始异常）。
  final String? location;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Surface(
      color: SurfaceLevel.page.colorOf(colorScheme),
      child: NullStatus(
        label: CommonStrings.pageNotFound,
        description: CommonStrings.pageNotFoundMessage,
        action: FilledButton(
          onPressed: () => context.go(RoutePaths.feed),
          child: const Text(CommonStrings.backToHome),
        ),
        illustration: const _RouteErrorIllustration(),
      ),
    );
  }
}

/// 错误态插图：以主题错误色绘制的警告图标。
class _RouteErrorIllustration implements Illustration {
  const _RouteErrorIllustration();

  @override
  Glyph get glyph => AppGlyphs.warning;

  @override
  bool get isError => true;
}

/// go_router 的 errorBuilder。
Widget buildRouteErrorPage(BuildContext context, GoRouterState state) {
  return RouteErrorPage(location: state.uri.path);
}
