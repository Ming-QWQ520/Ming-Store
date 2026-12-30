import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart';

import 'package:ming_store/shared/widgets/app_state_views.dart';
import 'package:ming_store/features/feed/presentation/widgets/infinite_scroll_listener.dart';
import 'package:ming_store/features/feed/presentation/widgets/load_more_footer.dart';
import 'package:ming_store/features/detail/data/repo_list_providers.dart';
import 'package:ming_store/features/detail/presentation/widgets/repo_scaffold.dart';

/// 分页列表的三态 sliver：加载中 / 错误（可重试）/ 空态 / 条目 + 底部加载更多。
///
/// 数据为空但正在刷新时仍显示空态，避免刷新瞬间整页变成加载指示器。
List<Widget> pagedSlivers<T>({
  required BuildContext context,
  required AsyncValue<PagedState<T>> state,
  required Widget Function(BuildContext context, T item, int index) itemBuilder,
  required VoidCallback onRetry,
  required VoidCallback onLoadMore,
  required String emptyMessage,
  Widget? emptyAction,
}) {
  return switch (state) {
    AsyncError(:final error) => [
      SliverFillRemaining(
        hasScrollBody: false,
        child: ErrorView(error: error, onRetry: onRetry),
      ),
    ],
    AsyncData(:final value) when value.isEmpty && !state.isLoading => [
      SliverFillRemaining(
        hasScrollBody: false,
        child: EmptyView(message: emptyMessage, action: emptyAction),
      ),
    ],
    AsyncData(:final value) => [
      SliverList.builder(
        itemCount: value.items.length + 1,
        itemBuilder: (context, index) => index == value.items.length
            ? LoadMoreFooter(
                isLoadingMore: value.isLoadingMore,
                hasMore: value.hasMore,
                error: value.loadMoreError,
                onLoadMore: onLoadMore,
              )
            : itemBuilder(context, value.items[index], index),
      ),
    ],
    _ => [
      SliverFillRemaining(
        hasScrollBody: false,
        child: const LoadingView(),
      ),
    ],
  };
}

/// 分页列表主体：滚动到底自动加载，底部留出安全区 / 悬浮操作栏的空间。
class PagedBody<T> extends StatelessWidget {
  const PagedBody({
    super.key,
    required this.state,
    required this.itemBuilder,
    required this.onRetry,
    required this.onLoadMore,
    required this.emptyMessage,
    this.emptyAction,
    this.controller,
    this.addTopPadding = true,
    this.header,
  });

  final AsyncValue<PagedState<T>> state;
  final Widget Function(BuildContext context, T item, int index) itemBuilder;
  final VoidCallback onRetry;
  final VoidCallback onLoadMore;
  final String emptyMessage;
  final Widget? emptyAction;

  /// 嵌套在 NestedScrollView 中时传入内层控制器；独立页面留空。
  final ScrollController? controller;

  /// 独立页面需要为悬浮栏预留顶部留白（[PageTopInset]）；嵌套在外层滚动视图中时关闭。
  final bool addTopPadding;

  /// 列表上方的附加内容（筛选条件等）。
  final Widget? header;

  @override
  Widget build(BuildContext context) {
    final header = this.header;
    return InfiniteScrollListener(
      onLoadMore: onLoadMore,
      child: CustomScrollView(
        controller: controller,
        slivers: [
          if (addTopPadding) const SliverToBoxAdapter(child: PageTopInset()),
          if (header != null)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              sliver: SliverToBoxAdapter(child: header),
            ),
          ...pagedSlivers<T>(
            context: context,
            state: state,
            itemBuilder: itemBuilder,
            onRetry: onRetry,
            onLoadMore: onLoadMore,
            emptyMessage: emptyMessage,
            emptyAction: emptyAction,
          ),
          SliverToBoxAdapter(
            child: SizedBox(height: context.bottomInset + 8),
          ),
        ],
      ),
    );
  }
}

/// 以分页列表为主体内容的子页面。
class PagedPage<T> extends StatelessWidget {
  const PagedPage({
    super.key,
    required this.title,
    required this.state,
    required this.itemBuilder,
    required this.onRetry,
    required this.onLoadMore,
    required this.emptyMessage,
    this.emptyAction,
    this.header,
    this.actions = const [],
  });

  final String title;
  final AsyncValue<PagedState<T>> state;
  final Widget Function(BuildContext context, T item, int index) itemBuilder;
  final VoidCallback onRetry;
  final VoidCallback onLoadMore;
  final String emptyMessage;
  final Widget? emptyAction;
  final Widget? header;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return RepoScaffold(
      title: title,
      actions: actions,
      body: PagedBody<T>(
        state: state,
        itemBuilder: itemBuilder,
        onRetry: onRetry,
        onLoadMore: onLoadMore,
        emptyMessage: emptyMessage,
        emptyAction: emptyAction,
        header: header,
      ),
    );
  }
}
