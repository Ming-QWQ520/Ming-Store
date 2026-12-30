import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:prism_ui/prism_ui.dart';

import 'package:ming_store/core/download/download_manager.dart';
import 'package:ming_store/core/providers/settings_provider.dart';
import 'package:ming_store/shared/l10n/common_strings.dart';
import 'package:ming_store/shared/utils/format_utils.dart';
import 'package:ming_store/app/router/app_router.dart';
import 'package:ming_store/app/router/route_paths.dart';

/// 后台下载进行中时显示在顶部的“灵动岛”胶囊。
///
/// 由 [dynamicIslandEnabledProvider] 与 [downloadManagerProvider] 中的活动任务驱动：
/// 显示总进度环、百分比、合计速度与任务数；点击跳转到下载页。
/// 液态玻璃开启时用 prism_ui 的 [LiquidGlass] 作为材质，否则为实色表面 + 阴影。
class DynamicIsland extends ConsumerWidget {
  const DynamicIsland({super.key});

  static const Duration _slideDuration = Duration(milliseconds: 350);
  static const Duration _fadeDuration = Duration(milliseconds: 250);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled = ref.watch(dynamicIslandEnabledProvider);
    final progress = ref.watch(
      downloadManagerProvider.select((state) => state.overallProgress),
    );
    final speed = ref.watch(
      downloadManagerProvider.select((state) => state.totalSpeed),
    );
    final taskCount = ref.watch(
      downloadManagerProvider.select((state) => state.activeTasks.length),
    );
    final visible = enabled && taskCount > 0;
    final colorScheme = Theme.of(context).colorScheme;
    final percent = (progress.clamp(0, 1) * 100).round();

    final textStyle = AppTextStyle.caption1
        .of(context, emphasized: true)
        .copyWith(color: colorScheme.onSurface);
    final content = Padding(
      padding: const EdgeInsetsDirectional.only(start: 12, end: 14, top: 8, bottom: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          _ProgressRing(
            progress: progress,
            color: colorScheme.primary,
            track: colorScheme.onSurface.opacity12,
          ),
          const SizedBox(width: 8),
          Text('$percent%', style: textStyle),
          const SizedBox(width: 8),
          Text(
            formatSpeed(speed),
            style: textStyle.copyWith(color: colorScheme.onSurfaceVariant),
          ),
          const SizedBox(width: 6),
          Text(
            CommonStrings.downloadTaskCount(taskCount),
            style: textStyle.copyWith(color: colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );

    final Widget material = LiquidGlassScope.of(context)
        ? LiquidGlass(style: LiquidGlassStyle.pill(colorScheme), child: content)
        : DecoratedBox(
            decoration: ShapeDecoration(
              color: SurfaceLevel.floatingOf(colorScheme).colorOf(colorScheme),
              shape: AppShape.full,
              shadows: dockShadows(colorScheme),
            ),
            child: content,
          );

    // 外层已有 SafeArea 时这里读到的是 0，两种放置方式都只会留出一次安全区。
    final topInset = MediaQuery.paddingOf(context).top + 8;
    return Padding(
      padding: EdgeInsets.only(top: topInset),
      child: Align(
        alignment: Alignment.topCenter,
        child: IgnorePointer(
          ignoring: !visible,
          child: ExcludeSemantics(
            excluding: !visible,
            child: AnimatedSlide(
              offset: visible ? Offset.zero : const Offset(0, -1.5),
              duration: context.motionDuration(_slideDuration),
              curve: Easing.emphasizedDecelerate,
              child: AnimatedOpacity(
                opacity: visible ? 1 : 0,
                duration: context.motionDuration(_fadeDuration),
                child: Semantics(
                  button: true,
                  label: '$percent%, ${CommonStrings.downloadTaskCount(taskCount)}',
                  child: PressRegion(
                    onTap: visible ? () => _openDownloads(context, ref) : null,
                    shape: AppShape.full,
                    child: material,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 灵动岛悬浮在路由树之外（与 Router 同级），点击时优先取树中的 GoRouter，
/// 取不到时回退到全局 [routerProvider]，保证总能跳转到下载页。
void _openDownloads(BuildContext context, WidgetRef ref) {
  final GoRouter? inherited = GoRouter.maybeOf(context);
  if (inherited != null) {
    inherited.go(RoutePaths.downloads);
    return;
  }
  final GoRouter fallback = ref.read(routerProvider);
  fallback.go(RoutePaths.downloads);
}

/// 细进度环（底环 + 主题色进度弧）。
class _ProgressRing extends StatelessWidget {
  const _ProgressRing({
    required this.progress,
    required this.color,
    required this.track,
  });

  final double progress;
  final Color color;
  final Color track;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: 18,
      child: CustomPaint(
        painter: _RingPainter(
          progress: progress.clamp(0.0, 1.0),
          color: color,
          track: track,
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.progress,
    required this.color,
    required this.track,
  });

  final double progress;
  final Color color;
  final Color track;

  static const double _strokeWidth = 2.5;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = size.shortestSide / 2 - _strokeWidth / 2;
    final rect = Rect.fromCircle(center: size.center(Offset.zero), radius: radius);
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _strokeWidth
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, 0, math.pi * 2, false, base..color = track);
    if (progress > 0) {
      canvas.drawArc(
        rect,
        -math.pi / 2,
        math.pi * 2 * progress,
        false,
        base..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(_RingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.color != color ||
      oldDelegate.track != track;
}
