import 'dart:async';
import 'dart:developer' as developer;

import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:ming_store/core/network/github_api.dart';
import 'package:ming_store/core/network/github_models.dart';
import 'package:ming_store/core/providers/github_provider.dart';
import 'package:ming_store/core/providers/settings_provider.dart';
import 'package:ming_store/features/feed/data/feed_providers.dart' show noAutomaticRetry;

part 'search_providers.g.dart';

/// Star 数下限。
enum StarRange {
  any(null),
  over100(100),
  over1000(1000),
  over5000(5000);

  const StarRange(this.minStars);

  final int? minStars;
}

/// 最近更新时间范围。
enum UpdatedWithin {
  any(null),
  day(Duration(days: 1)),
  week(Duration(days: 7)),
  month(Duration(days: 30)),
  year(Duration(days: 365));

  const UpdatedWithin(this.duration);

  final Duration? duration;

  /// 转换为 API 的 `pushedAfter` 参数。
  DateTime? pushedAfter({DateTime? now}) {
    final duration = this.duration;
    if (duration == null) {
      return null;
    }
    return (now ?? DateTime.now()).subtract(duration);
  }
}

/// 搜索筛选条件（不可变）。
class SearchFilters {
  const SearchFilters({
    this.language,
    this.starRange = StarRange.any,
    this.updatedWithin = UpdatedWithin.any,
    this.sort = SearchSort.bestMatch,
  });

  final String? language;
  final StarRange starRange;
  final UpdatedWithin updatedWithin;
  final SearchSort sort;

  SearchFilters copyWith({
    String? language,
    bool clearLanguage = false,
    StarRange? starRange,
    UpdatedWithin? updatedWithin,
    SearchSort? sort,
  }) => SearchFilters(
    language: clearLanguage ? null : (language ?? this.language),
    starRange: starRange ?? this.starRange,
    updatedWithin: updatedWithin ?? this.updatedWithin,
    sort: sort ?? this.sort,
  );
}

/// 搜索结果状态。
class SearchState {
  const SearchState({
    required this.items,
    required this.query,
    this.page = 1,
    this.hasMore = false,
    this.isLoadingMore = false,
    this.loadMoreError,
    this.hasSearched = true,
  });

  /// 尚未发起任何搜索时的空闲状态。
  const SearchState.idle()
    : items = const <GitHubRepo>[],
      query = '',
      page = 1,
      hasMore = false,
      isLoadingMore = false,
      loadMoreError = null,
      hasSearched = false;

  final List<GitHubRepo> items;

  /// 本次请求使用的关键词。
  final String query;
  final int page;
  final bool hasMore;
  final bool isLoadingMore;
  final Object? loadMoreError;

  /// 是否已经发起过搜索（用于区分「空闲」与「无结果」）。
  final bool hasSearched;

  bool get isEmpty => items.isEmpty;

  SearchState copyWith({
    List<GitHubRepo>? items,
    String? query,
    int? page,
    bool? hasMore,
    bool? isLoadingMore,
    Object? loadMoreError,
    bool clearLoadMoreError = false,
    bool? hasSearched,
  }) => SearchState(
    items: items ?? this.items,
    query: query ?? this.query,
    page: page ?? this.page,
    hasMore: hasMore ?? this.hasMore,
    isLoadingMore: isLoadingMore ?? this.isLoadingMore,
    loadMoreError: clearLoadMoreError
        ? null
        : (loadMoreError ?? this.loadMoreError),
    hasSearched: hasSearched ?? this.hasSearched,
  );
}

/// 搜索：关键词防抖 400ms，筛选条件变化立即重新请求，结果分页。
///
/// 关键词与筛选条件保存在 Notifier 字段中（实例在 `invalidateSelf` 重建时复用），
/// `build` 无需读取上一次的 state。
@Riverpod(retry: noAutomaticRetry)
class Search extends _$Search {
  static const debounceDuration = Duration(milliseconds: 400);

  Timer? _debounce;
  String _query = '';
  bool _hasSearched = false;
  SearchFilters _filters = const SearchFilters();

  @override
  Future<SearchState> build() async {
    ref.onDispose(() => _debounce?.cancel());
    if (!_hasSearched) {
      return const SearchState.idle();
    }
    final page = await _fetch(1);
    return SearchState(
      items: page.items,
      query: _query,
      page: page.page,
      hasMore: page.hasMore,
    );
  }

  Future<Page<GitHubRepo>> _fetch(int page) {
    final filters = _filters;
    return ref.read(githubApiProvider).searchRepositories(
      query: _query,
      sort: filters.sort,
      order: 'desc',
      page: page,
      perPage: ref.read(settingsProvider).feedPageSize,
      language: filters.language,
      minStars: filters.starRange.minStars,
      pushedAfter: filters.updatedWithin.pushedAfter(),
    );
  }

  SearchState? get _current => switch (state) {
    AsyncData<SearchState>(:final value) => value,
    _ => null,
  };

  /// 输入变化：400ms 内没有新输入才发起请求。
  void updateQuery(String query) {
    _query = query.trim();
    _debounce?.cancel();
    _debounce = Timer(debounceDuration, () {
      _debounce = null;
      _hasSearched = _query.isNotEmpty;
      if (ref.mounted) {
        ref.invalidateSelf();
      }
    });
  }

  /// 提交搜索（键盘搜索键）：立即用当前关键词请求。
  void submit() {
    _debounce?.cancel();
    _debounce = null;
    _hasSearched = _query.isNotEmpty;
    ref.invalidateSelf();
  }

  /// 重新请求当前搜索。
  Future<void> refresh() async {
    if (!_hasSearched) {
      return;
    }
    ref.invalidateSelf();
    try {
      await future;
    } on Object catch (error, stackTrace) {
      // 错误由 state 承载并在 UI 展示，这里只记录日志。
      developer.log(
        '搜索刷新失败',
        name: 'search',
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
        '搜索加载更多失败',
        name: 'search',
        error: error,
        stackTrace: stackTrace,
      );
      if (!ref.mounted) {
        return;
      }
      state = AsyncData(current.copyWith(loadMoreError: error));
    }
  }

  /// 筛选条件变化立即重新请求；没有关键词时不请求。
  void _applyFilters(SearchFilters next) {
    if (next.language == _filters.language &&
        next.starRange == _filters.starRange &&
        next.updatedWithin == _filters.updatedWithin &&
        next.sort == _filters.sort) {
      return;
    }
    _filters = next;
    _debounce?.cancel();
    _debounce = null;
    _hasSearched = _query.isNotEmpty;
    ref.invalidateSelf();
  }

  /// 当前生效的筛选条件（供 UI 展示选中态）。
  SearchFilters get filters => _filters;

  void setLanguage(String? language) => _applyFilters(
    _filters.copyWith(language: language, clearLanguage: language == null),
  );

  void setStarRange(StarRange range) =>
      _applyFilters(_filters.copyWith(starRange: range));

  void setUpdatedWithin(UpdatedWithin within) =>
      _applyFilters(_filters.copyWith(updatedWithin: within));

  void setSort(SearchSort sort) => _applyFilters(_filters.copyWith(sort: sort));
}
