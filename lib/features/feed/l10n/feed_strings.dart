/// 首页信息流文案（禁止在 Widget 中硬编码字符串）。
abstract final class FeedStrings {
  static const title = '发现';

  // 排序
  static const sortStars = 'Star';
  static const sortUpdated = '最近更新';
  static const sortCreated = '最近创建';

  // 语言筛选
  static const languageAll = '全部';
  static const languageDart = 'Dart';
  static const languageKotlin = 'Kotlin';
  static const languagePython = 'Python';
  static const languageRust = 'Rust';
  static const languageTypeScript = 'TypeScript';
  static const languageGo = 'Go';
  static const languageCpp = 'C++';
  static const languageJava = 'Java';
  static const languageSwift = 'Swift';

  // 卡片
  static const starLabel = 'Star';
  static const favorite = '收藏';
  static const unfavorite = '取消收藏';
  static const downloaded = '已下载';
  static const updatedPrefix = '更新于';

  // 列表状态
  static const empty = '暂无项目，下拉刷新试试';
  static const retry = '重试';
  static const loadMore = '加载更多';
  static const loadingMore = '加载中…';
  static const loadMoreFailed = '加载失败，点击重试';
  static const noMore = '没有更多了';
  static const refresh = '刷新';
  static const refreshing = '正在刷新';
  static const refreshFailed = '刷新失败，已保留当前列表';
}
