/// 下载核心模块的中文文案（通知栏、失败原因、安装提示）。
///
/// 通知栏文案中的 `{filename}`、`{progress}`、`{networkSpeed}` 是 background_downloader
/// 的占位符，会在显示时替换为实际值。
library;

import 'package:ming_store/core/download/download_backend.dart';

abstract final class DownloadStrings {
  static const String notificationRunningTitle = '{filename}';
  static const String notificationRunningBody = '{progress} · {networkSpeed}';
  static const String notificationCompleteTitle = '下载完成';
  static const String notificationCompleteBody = '{filename}';
  static const String notificationPausedTitle = '已暂停';
  static const String notificationPausedBody = '{filename}';
  static const String notificationErrorTitle = '下载失败';
  static const String notificationErrorBody = '{filename}';

  /// 通知栏的完整配置。
  static const DownloadNotificationText notificationText = DownloadNotificationText(
    runningTitle: notificationRunningTitle,
    runningBody: notificationRunningBody,
    completeTitle: notificationCompleteTitle,
    completeBody: notificationCompleteBody,
    pausedTitle: notificationPausedTitle,
    pausedBody: notificationPausedBody,
    errorTitle: notificationErrorTitle,
    errorBody: notificationErrorBody,
  );

  static const String failed = '下载失败，请检查网络后重试';
  static const String failedWithReason = '下载失败：{reason}';
  static const String notFound = '下载地址不存在或已失效（404）';
  static const String fileMissing = '下载文件不存在，请重新下载';

  static const String reasonHttp = '服务器返回错误（HTTP {code}）';
  static const String reasonConnection = '网络连接失败或超时';
  static const String reasonStorage = '本地存储空间不足或无法写入';
  static const String reasonUrl = '下载地址无效';
  static const String reasonResume = '无法从断点继续下载';
  static const String reasonGeneral = '发生未知错误';

  static const String installTitle = '安装应用';
  static const String installMessage = '{fileName} 已下载完成并通过校验，是否立即安装？';
  static const String installUnverified = '文件校验未通过，无法安装';
  static const String installButton = '安装';
  static const String laterButton = '稍后';
  static const String okButton = '知道了';
  static const String errorTitle = '出错了';

  static const String fileOpenFailed = '打开文件失败';
  static const String fileMissingOnOpen = '文件不存在，可能已被删除';

  static String reasonOf(DownloadFailureReason reason, {int? httpCode}) =>
      switch (reason) {
        DownloadFailureReason.http => reasonHttp.replaceFirst(
          '{code}',
          '${httpCode ?? ''}',
        ),
        DownloadFailureReason.connection => reasonConnection,
        DownloadFailureReason.storage => reasonStorage,
        DownloadFailureReason.url => reasonUrl,
        DownloadFailureReason.resume => reasonResume,
        DownloadFailureReason.general => reasonGeneral,
      };

  static String failedOf(DownloadFailureReason? reason, {int? httpCode}) {
    if (reason == null) return failed;
    return failedWithReason.replaceFirst(
      '{reason}',
      reasonOf(reason, httpCode: httpCode),
    );
  }
}
