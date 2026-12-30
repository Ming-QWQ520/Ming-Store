import 'dart:developer' as developer;

import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:ming_store/core/network/github_api.dart';
import 'package:ming_store/core/network/github_models.dart';
import 'package:ming_store/core/providers/github_provider.dart';
import 'package:ming_store/core/providers/settings_provider.dart';

part 'feed_providers.g.dart';

/// 首页信息流状态：列表 + 筛选条件 + 分页进度。
class FeedState {
  const FeedState({
    required this.items,
    required this.sort,
    this.language,
    this.page = 1,
    this.hasMore = false,
    this.isLoadingMore = false,
    this.loadMoreError,
  });

  final List<GitHubRepo> items;
  final FeedSort sort;
  final String? language;
  final int page;
  final bool hasMore;
  final bool isLoadingMore;

  /// 追加下一页失败时的错误；列表数据保留，底部提供重试。
  final Object? loadMoreError;

  bool get isEmpty => items.isEmpty;

  FeedState copyWith({
    List<GitHubRepo>? items,
    FeedSort? sort,
    String? language,
    bool clearLanguage = false,
    int? page,
    bool? hasMore,
    bool? isLoadingMore,
    Object? loadMoreError,
    bool clearLoadMoreError = false,
  }) => FeedState(
    items: items ?? this.items,
    sort: sort ?? this.sort,
    language: clearLanguage ? null : (language ?? this.language),
    page: page ?? this.page,
    hasMore: hasMore ?? this.hasMore,
    isLoadingMore: isLoadingMore ?? this.isLoadingMore,
    loadMoreError: clearLoadMoreError
        ? null
        : (loadMoreError ?? this.loadMoreError),
  );
}

/// 首页信息流：近期热门 / 最近更新 / 最近创建，支持语言筛选与无限滚动。
///
/// 筛选条件保存在 Notifier 字段中：Notifier 实例在 `invalidateSelf` 重建时复用，
/// 因此 `build` 无需读取上一次的 state（首次构建时读取会抛错）。
@riverpod
class Feed extends _$Feed {
  FeedSort _sort = FeedSort.stars;
  String? _language;

  @override
  Future<FeedState> build() async {
    final page = await _fetch(1);
    return FeedState(
      items: page.items,
      sort: _sort,
      language: _language,
      page: page.page,
      hasMore: page.hasMore,
    );
  }

  Future<Page<GitHubRepo>> _fetch(int page) {
    final pageSize = ref.read(settingsProvider).feedPageSize;
    return ref.read(githubApiProvider).listFeedRepositories(
      sort: _sort,
      language: _language,
      page: page,
      perPage: pageSize,
    );
  }

  FeedState? get _current => switch (state) {
    AsyncData<FeedState>(:final value) => value,
    _ => null,
  };

  /// 下拉刷新：重新请求第一页。
  ///
  /// 失败时错误已进入 state，由 UI 的错误态展示；这里只记录日志，
  /// 避免下拉刷新手势收到未处理的异步异常。
  Future<void> refresh() async {
    ref.invalidateSelf();
    try {
      await future;
    } on Object catch (error, stackTrace) {
      developer.log(
        '首页刷新失败',
        name: 'feed',
        error: error,
        stackTrace: stackTrace,
      );
    }
  }

  /// 滚动到底部时追加下一页。
  Future<void> loadMore() async {
    final current = _current;
    if (current == null || !current.hasMore || current.isLoadingMore) {
      return;
    }
    state = AsyncData(
      current.copyWith(isLoadingMore: true, clearLoadMoreError: true),
    );
    try {
      final page = await _fetch(current.page + 1);
      if (!ref.mounted) {
        return;
      }
      state = AsyncData(
        current.copyWith(
          items: [...current.items, ...page.items],
          page: page.page,
          hasMore: page.hasMore,
          isLoadingMore: false,
          clearLoadMoreError: true,
        ),
      );
    } on Object catch (error, stackTrace) {
      developer.log(
        '首页加载更多失败',
        name: 'feed',
        error: error,
        stackTrace: stackTrace,
      );
      if (!ref.mounted) {
        return;
      }
      state = AsyncData(current.copyWith(loadMoreError: error));
    }
  }

  /// 切换排序：先同步筛选状态让控件立即回弹到位，再重新请求第一页。
  void setSort(FeedSort sort) {
    if (sort == _sort) {
      return;
    }
    _sort = sort;
    _adoptFilters();
  }

  /// 切换语言筛选（null 表示全部）：重新请求第一页。
  void setLanguage(String? language) {
    if (language == _language) {
      return;
    }
    _language = language;
    _adoptFilters();
  }

  void _adoptFilters() {
    final current = _current;
    if (current != null) {
      state = AsyncData(
        current.copyWith(
          sort: _sort,
          language: _language,
          clearLanguage: _language == null,
          clearLoadMoreError: true,
        ),
      );
    }
    ref.invalidateSelf();
  }
}
