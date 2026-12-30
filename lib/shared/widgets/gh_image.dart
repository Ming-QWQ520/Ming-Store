import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart';

import 'package:ming_store/core/network/gh_proxy.dart';
import 'package:ming_store/core/providers/settings_provider.dart';

/// GitHub 资源图片：按设置决定是否经 gh-proxy 加速，占位与失败都用主题色圆形。
class GhImage extends StatelessWidget {
  const GhImage({
    super.key,
    required this.url,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.borderRadius = BorderRadius.zero,
    this.placeholder,
  });

  final String url;
  final double? width;
  final double? height;
  final BoxFit fit;
  final BorderRadius borderRadius;
  final Widget? placeholder;

  /// 根据设置构造实际加载地址（空地址原样返回）。
  static String resolveUrl(BuildContext context, String url) {
    if (url.isEmpty) return url;
    final container = ProviderScope.containerOf(context, listen: false);
    return GhProxy.wrap(url, enabled: container.read(useGhProxyProvider));
  }

  @override
  Widget build(BuildContext context) {
    final fallback = placeholder ?? _Placeholder(borderRadius: borderRadius);
    // 占位与失败的回调都会收到图片地址，这里统一返回同一个占位组件。
    Widget placeholderFor(BuildContext _, String __) => fallback;
    Widget errorFor(BuildContext _, String __, Object ___) => fallback;
    final imageUrl = resolveUrl(context, url);
    Widget image = imageUrl.isEmpty
        ? fallback
        : CachedNetworkImage(
            imageUrl: imageUrl,
            width: width,
            height: height,
            fit: fit,
            placeholder: placeholderFor,
            errorWidget: errorFor,
          );
    if (borderRadius != BorderRadius.zero) {
      image = ClipRRect(borderRadius: borderRadius, child: image);
    }
    return SizedBox(
      width: width,
      height: height,
      child: image,
    );
  }
}

/// 默认占位：一个居中的主题色圆形。
class _Placeholder extends StatelessWidget {
  const _Placeholder({required this.borderRadius});

  final BorderRadius borderRadius;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return ColoredBox(
      color: colorScheme.surfaceContainerHighest,
      child: Center(
        child: DecoratedBox(
          decoration: ShapeDecoration(
            color: colorScheme.onSurfaceVariant.opacity38,
            shape: AppShape.circle,
          ),
          child: const SizedBox.square(dimension: 12),
        ),
      ),
    );
  }
}
