import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import 'package:ming_store/core/error/app_exception.dart';
import 'package:ming_store/app/theme/app_glyphs.dart';
import 'package:ming_store/shared/l10n/common_strings.dart';

/// 空状态插图：以主题色绘制给定图标。
class _GlyphIllustration implements Illustration {
  const _GlyphIllustration(this._glyph, {bool isError = false})
    : _isError = isError;

  final Glyph _glyph;
  final bool _isError;

  @override
  Glyph get glyph => _glyph;

  @override
  bool get isError => _isError;
}

/// 页面级加载中视图（居中的 prism 加载指示器）。
class LoadingView extends StatelessWidget {
  const LoadingView({super.key, this.message});

  final String? message;

  @override
  Widget build(BuildContext context) {
    return Surface(
      color: SurfaceLevel.page.colorOf(context.colorScheme),
      child: Center(
        child: Semantics(
          label: message ?? CommonStrings.loading,
          child: const ActivityIndicator.page(),
        ),
      ),
    );
  }
}

/// 空数据视图；[message] 为空时显示通用文案，[action] 为可选操作按钮。
class EmptyView extends StatelessWidget {
  const EmptyView({super.key, this.message, this.action});

  final String? message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Surface(
      color: SurfaceLevel.page.colorOf(context.colorScheme),
      child: NullStatus(
        label: message ?? CommonStrings.noData,
        action: action,
        illustration: const _GlyphIllustration(AppGlyphs.library),
      ),
    );
  }
}

/// 错误视图：展示 [error] 对应的用户可读文案（速率限制附带剩余时间），
/// [onRetry] 非空时提供重试按钮。
class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.error, this.onRetry});

  final Object error;
  final VoidCallback? onRetry;

  /// 把任意异常转换为要展示的文案。
  static String messageOf(Object error) {
    final exception = toAppException(error);
    if (exception is RateLimitException) {
      return '${exception.userMessage}（${CommonStrings.rateLimitResetIn(exception.secondsUntilReset)}）';
    }
    return exception.userMessage;
  }

  @override
  Widget build(BuildContext context) {
    final onRetry = this.onRetry;
    return Surface(
      color: SurfaceLevel.page.colorOf(context.colorScheme),
      child: NullStatus(
        label: CommonStrings.loadFailed,
        description: messageOf(error),
        action: onRetry == null
            ? null
            : FilledButton(onPressed: onRetry, child: const Text(CommonStrings.retry)),
        illustration: const _GlyphIllustration(AppGlyphs.warning, isError: true),
      ),
    );
  }
}
