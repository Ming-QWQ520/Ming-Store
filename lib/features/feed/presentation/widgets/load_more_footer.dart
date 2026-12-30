import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

import 'package:ming_store/features/feed/l10n/feed_strings.dart';

/// 分页列表底部：加载中 / 失败重试 / 手动加载更多 / 没有更多。
class LoadMoreFooter extends StatelessWidget {
  const LoadMoreFooter({
    super.key,
    required this.isLoadingMore,
    required this.hasMore,
    required this.onLoadMore,
    this.error,
    this.showEnd = true,
  });

  final bool isLoadingMore;
  final bool hasMore;
  final Object? error;
  final VoidCallback onLoadMore;

  /// 没有更多时是否显示「没有更多了」。
  final bool showEnd;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final caption = AppTextStyle.footnote.of(context).copyWith(
      color: colorScheme.onSurfaceVariant,
    );
    final Widget? content;
    if (isLoadingMore) {
      content = Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          const ActivityIndicator(size: 18),
          Text(FeedStrings.loadingMore, style: caption),
        ],
      );
    } else if (error != null) {
      content = Text(
        FeedStrings.loadMoreFailed,
        style: caption.copyWith(color: colorScheme.error),
      );
    } else if (!hasMore) {
      content = showEnd ? Text(FeedStrings.noMore, style: caption) : null;
    } else {
      content = TextButton(
        onPressed: onLoadMore,
        child: Text(FeedStrings.loadMore),
      );
    }
    if (content == null) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Center(
        child: error != null && !isLoadingMore
            ? PressRegion(
                shape: AppShape.full,
                onTap: onLoadMore,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  child: content,
                ),
              )
            : content,
      ),
    );
  }
}
