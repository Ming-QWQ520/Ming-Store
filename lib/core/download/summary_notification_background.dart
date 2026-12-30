part of 'summary_notification.dart';

/// 通知动作的后台入口：用户点击“暂停全部”时由插件在独立 isolate 中调用。
///
/// “暂停全部”配置为 `showsUserInterface: false`，插件不会拉起界面，而是另起一个
/// FlutterEngine 调用本函数——App 在前台时同样如此，主 isolate 收不到这个动作。
/// 因此这里直接操作 background_downloader，不依赖 Riverpod 与下载管理器；
/// 任务状态的变化仍会经由已注册的组回调送达主 isolate，由下载管理器刷新汇总通知。
/// “继续全部”配置为 `showsUserInterface: true`，由主 isolate 处理，这里只是兜底。
@pragma('vm:entry-point')
void summaryNotificationActionBackground(NotificationResponse response) {
  WidgetsFlutterBinding.ensureInitialized();
  unawaited(_runBackgroundAction(response.actionId));
}

Future<void> _runBackgroundAction(String? actionId) async {
  try {
    final downloader = FileDownloader();
    switch (actionId) {
      case SummaryNotificationAction.pauseAll:
        await downloader.pauseAll(group: BackgroundDownloaderBackend.group);
      case SummaryNotificationAction.resumeAll:
        await downloader.resumeAll(group: BackgroundDownloaderBackend.group);
      default:
        // 点击通知主体（open）在主 isolate 中处理，这里无需操作
        return;
    }
  } on Exception catch (error) {
    debugPrint('处理通知栏下载动作失败（$actionId）：$error');
  }
}
