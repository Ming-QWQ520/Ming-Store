/// 下载核心模块的中文文案（通知栏、失败原因、安装提示）。
///
/// 通知栏文案中的 `{displayName}`、`{progress}`、`{networkSpeed}` 是 background_downloader
/// 的占位符，会在显示时替换为实际值。文件名统一使用 `{displayName}`（Release 资产的原始
/// 文件名）而不是 `{filename}`（带 owner_repo_tag 前缀的本地存储名）。
library;

import 'package:ming_store/core/download/download_backend.dart';

abstract final class DownloadStrings {
  static const String notificationRunningTitle = '{displayName}';
  static const String notificationRunningBody = '{progress} · {networkSpeed}';
  static const String notificationCompleteTitle = '下载完成';
  static const String notificationCompleteBody = '{displayName}';
  static const String notificationPausedTitle = '已暂停';
  static const String notificationPausedBody = '{displayName}';
  static const String notificationErrorTitle = '下载失败';
  static const String notificationErrorBody = '{displayName}';

  // ---- 汇总通知（flutter_local_notifications，显示总进度与“暂停全部 / 继续全部”）----
  static const String summaryChannelName = '下载进度';
  static const String summaryChannelDescription = '显示下载总进度，并提供“暂停全部 / 继续全部”操作';
  static const String summaryRunningTitle = '正在下载 {count} 个文件';
  static const String summaryPausedTitle = '下载已暂停';
  static const String summaryBody = '已完成 {finished} / 总计 {total}';
  static const String summaryPausedSuffix = '，已暂停 {paused}';
  static const String summaryPauseAll = '暂停全部';
  static const String summaryResumeAll = '继续全部';

  /// 汇总通知标题：有进行中任务时显示数量，否则说明已全部暂停。
  static String summaryTitleOf({required int running}) => running > 0
      ? summaryRunningTitle.replaceFirst('{count}', '$running')
      : summaryPausedTitle;

  /// 汇总通知正文，例如“已完成 2 / 总计 5，已暂停 1”。
  static String summaryBodyOf({
    required int finished,
    required int total,
    required int paused,
  }) {
    final base = summaryBody
        .replaceFirst('{finished}', '$finished')
        .replaceFirst('{total}', '$total');
    if (paused <= 0) return base;
    return '$base${summaryPausedSuffix.replaceFirst('{paused}', '$paused')}';
  }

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
  static const String fileOpenNoApp = '没有可以打开此文件的应用';
  static const String fileOpenPermissionDenied = '没有读取此文件的权限';
  static const String fileOpenError = '打开文件失败：{message}';

  static const String apkMissing = '安装包不存在，请重新下载';
  static const String apkNoInstaller = '未找到可用的应用安装器';
  static const String apkInstallPermissionDenied = '没有安装应用的权限，请在系统设置中允许安装未知来源应用';
  static const String apkOpenError = '打开安装包失败：{message}';
  static const String hashComputeFailed = '无法计算文件校验值';

  static String fileOpenErrorOf(String message) =>
      fileOpenError.replaceFirst('{message}', message);

  static String apkOpenErrorOf(String message) =>
      apkOpenError.replaceFirst('{message}', message);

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
