/// 下载管理页的中文文案。
abstract final class DownloadsStrings {
  static const String title = '下载';

  static const String completedOf = '已完成 {done} / 总计 {total}';
  static const String bytesOf = '{downloaded} / {total}';
  static const String bytesUnknownTotal = '{downloaded}';

  static const String pauseAll = '全部暂停';
  static const String resumeAll = '全部继续';
  static const String clearCompleted = '清除已完成';

  static const String pause = '暂停';
  static const String resume = '继续';
  static const String cancel = '取消';
  static const String retry = '重试';
  static const String redownload = '重新下载';
  static const String discard = '放弃';
  static const String install = '安装';
  static const String openFile = '打开';
  static const String remove = '移除';

  static const String discardTitle = '放弃这个下载？';
  static const String discardMessage = '将删除这条下载记录与未通过校验的残留文件。';
  static const String confirmDiscard = '放弃';

  static const String emptyMessage = '还没有下载任务。在项目详情页或 Library 中下载、更新文件后，会在这里显示进度。';

  static const String verified = 'SHA-256 已校验';
  static const String unverified = 'SHA-256 校验失败';
  static const String noChecksum = '发布方未提供校验值';
  static const String hashPrefix = 'SHA-256 {hash}';

  static String completedCount(int done, int total) => completedOf
      .replaceFirst('{done}', '$done')
      .replaceFirst('{total}', '$total');

  static String bytes(String downloaded, String total) =>
      bytesOf.replaceFirst('{downloaded}', downloaded).replaceFirst('{total}', total);

  static String bytesWithoutTotal(String downloaded) =>
      bytesUnknownTotal.replaceFirst('{downloaded}', downloaded);

  static String shortHash(String sha256) => hashPrefix.replaceFirst(
    '{hash}',
    sha256.length > 12 ? sha256.substring(0, 12) : sha256,
  );
}
