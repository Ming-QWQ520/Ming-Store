import 'package:flutter/widgets.dart';

/// 滚动接近底部时触发加载更多。
///
/// 同一帧内可能收到多条滚动通知，这里用帧后回调合并，保证每帧最多触发一次；
/// 是否真的需要请求由各列表 Notifier 根据 `hasMore` / `isLoadingMore` 判断。
class InfiniteScrollListener extends StatefulWidget {
  const InfiniteScrollListener({
    super.key,
    required this.onLoadMore,
    this.threshold = 400,
    required this.child,
  });

  final Widget child;
  final VoidCallback onLoadMore;

  /// 距底部剩余多少逻辑像素时触发。
  final double threshold;

  @override
  State<InfiniteScrollListener> createState() => _InfiniteScrollListenerState();
}

class _InfiniteScrollListenerState extends State<InfiniteScrollListener> {
  bool _scheduled = false;

  bool _handleNotification(ScrollNotification notification) {
    // 只响应直接子级滚动视图，忽略嵌套的横向列表等内部滚动。
    if (notification.depth != 0 || notification.metrics.axis != Axis.vertical) {
      return false;
    }
    // 只响应用户产生的位移：ScrollEnd 与内容增高引起的零位移更新不重复触发，
    // 避免一次滚动在下一页加载完成后立刻再加载一页。
    if (notification is ScrollUpdateNotification &&
        (notification.scrollDelta ?? 0) != 0 &&
        notification.metrics.extentAfter < widget.threshold) {
      _scheduleLoadMore();
    }
    return false;
  }

  void _scheduleLoadMore() {
    if (_scheduled) {
      return;
    }
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      if (mounted) {
        widget.onLoadMore();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return NotificationListener<ScrollNotification>(
      onNotification: _handleNotification,
      child: widget.child,
    );
  }
}
