/// Library 页面的中文文案。
abstract final class LibraryStrings {
  static const String title = 'Library';
  static const String emptyMessage = '还没有已下载的文件。在项目详情页下载 Release 后，文件会归档在这里。';

  static const String checkAllUpdates = '全部检查更新';
  static const String localVersion = '本地版本 {tag}';
  static const String untagged = '非 Release 文件';
  static const String filesCount = '{count} 个文件';
  static const String hasUpdate = '有更新 {tag}';
  static const String upToDate = '已是最新';
  static const String checking = '检查中…';
  static const String checkFailed = '检查失败，点击重试';
  static const String update = '更新';

  static const String install = '安装';
  static const String open = '打开';
  static const String delete = '删除';
  static const String deleteTitle = '删除文件？';
  static const String deleteMessage = '将删除本地文件「{fileName}」及其记录，并取消对应的下载任务。';
  static const String deleteConfirm = '删除';
  static const String cancel = '取消';
  static const String fileMissing = '文件不存在，请重新下载';
  static const String unverifiedBlocked = '该文件未通过校验，请先重新下载';
  static const String deleteFailed = '删除文件失败';

  static String localVersionOf(String tag) =>
      localVersion.replaceFirst('{tag}', tag.isEmpty ? untagged : tag);

  static String updateOf(String tag) => hasUpdate.replaceFirst('{tag}', tag);

  static String fileCount(int count) => filesCount.replaceFirst('{count}', '$count');

  static String deleteMessageOf(String fileName) =>
      deleteMessage.replaceFirst('{fileName}', fileName);
}
