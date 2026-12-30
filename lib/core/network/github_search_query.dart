import 'package:ming_store/shared/utils/format_utils.dart';

import 'package:ming_store/core/network/github_api.dart';

/// GitHub 搜索 API（`/search/repositories`）的 `q` / `sort` 参数构造。
///
/// 首页信息流没有专用接口，只能借助搜索接口限定「近期活跃 + 一定 Star 数」来
/// 近似「近期热门 / 最近更新 / 最近创建」。GitHub 要求日期使用 `yyyy-MM-dd`。
abstract final class GitHubSearchQuery {
  /// 首页「Star 最多」：近 30 天有推送且至少 200 Star，排除长期不维护的老项目。
  static const int feedMinStars = 200;

  /// 首页「最近创建」：新建仓库 Star 普遍很少，阈值必须放低才能有内容。
  static const int feedCreatedMinStars = 50;

  static const Duration feedPushedWindow = Duration(days: 30);
  static const Duration feedCreatedWindow = Duration(days: 14);

  /// 首页信息流的 `q`。
  static String feed(FeedSort sort, {required DateTime now, String? language}) {
    final buffer = StringBuffer();
    switch (sort) {
      case FeedSort.stars:
        buffer.write(
          'stars:>=$feedMinStars '
          'pushed:>${formatDate(now.subtract(feedPushedWindow))}',
        );
      case FeedSort.updated:
        buffer.write('stars:>=$feedMinStars');
      case FeedSort.created:
        buffer.write(
          'created:>${formatDate(now.subtract(feedCreatedWindow))} '
          'stars:>=$feedCreatedMinStars',
        );
    }
    _appendLanguage(buffer, language);
    return buffer.toString();
  }

  /// 首页信息流对应的 `sort` 参数。
  static String feedSortParam(FeedSort sort) => switch (sort) {
    FeedSort.stars => 'stars',
    FeedSort.updated => 'updated',
    FeedSort.created => 'created',
  };

  /// 搜索页的 `q`：用户关键词 + 可选的限定词。
  static String search({
    required String query,
    String? language,
    int? minStars,
    DateTime? createdAfter,
    DateTime? pushedAfter,
  }) {
    final buffer = StringBuffer(query.trim());
    _appendLanguage(buffer, language);
    if (minStars != null && minStars > 0) buffer.write(' stars:>=$minStars');
    if (createdAfter != null) {
      buffer.write(' created:>${formatDate(createdAfter)}');
    }
    if (pushedAfter != null) buffer.write(' pushed:>${formatDate(pushedAfter)}');
    // 关键词为空时只剩限定词，去掉拼接产生的前导空格。
    return buffer.toString().trim();
  }

  /// 搜索排序参数；`bestMatch` 是 GitHub 默认值，不传才能命中默认相关性排序。
  static String? sortParam(SearchSort sort) => switch (sort) {
    SearchSort.bestMatch => null,
    SearchSort.stars => 'stars',
    SearchSort.forks => 'forks',
    SearchSort.updated => 'updated',
  };

  static void _appendLanguage(StringBuffer buffer, String? language) {
    final trimmed = language?.trim() ?? '';
    if (trimmed.isEmpty) return;
    buffer.write(' language:$trimmed');
  }
}
