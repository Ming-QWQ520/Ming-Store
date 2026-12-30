/// 跨功能模块共用的中文文案（错误页、三态视图、外链、翻译切换、底部导航）。
abstract final class CommonStrings {
  // ---- 底部导航 ----
  static const String navFeed = '发现';
  static const String navSearch = '搜索';
  static const String navDownloads = '下载';
  static const String navLibrary = '资料库';
  static const String navSettings = '设置';

  // ---- 通用操作 ----
  static const String retry = '重试';
  static const String back = '返回';
  static const String backToHome = '返回首页';
  static const String confirm = '确定';
  static const String cancel = '取消';
  static const String save = '保存';
  static const String delete = '删除';
  static const String edit = '编辑';
  static const String add = '添加';
  static const String copy = '复制';
  static const String copied = '已复制';
  static const String more = '更多';
  static const String openInBrowser = '在浏览器中打开';

  // ---- 三态视图 ----
  static const String loading = '加载中';
  static const String noData = '暂无数据';
  static const String loadFailed = '加载失败';

  // ---- 翻译 ----
  static const String original = '原文';
  static const String translated = '译文';
  static const String translationFailed = '翻译失败';

  // ---- 路由错误页 ----
  static const String pageNotFound = '页面不存在';
  static const String pageNotFoundMessage = '你访问的页面不存在，或链接地址有误。';

  // ---- 外链 ----
  static const String openLinkFailed = '无法打开链接';

  /// 速率限制时的剩余时间提示。
  static String rateLimitResetIn(int seconds) => '约 $seconds 秒后恢复';

  /// 灵动岛中的任务数。
  static String downloadTaskCount(int count) => '$count 个任务';
}
