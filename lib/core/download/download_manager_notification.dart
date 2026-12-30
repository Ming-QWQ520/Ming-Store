part of 'download_manager.dart';

/// 汇总通知出口：生产环境使用 flutter_local_notifications，测试中覆盖为伪实现。
///
/// 插件在首次读取本 Provider 时初始化，并注册通知栏点击的回调；
/// 下载管理器每次状态变化后都会把 [contentOf] 的结果同步到这里。
final summaryNotificationSinkProvider = Provider<SummaryNotificationSink>((
  ref,
) {
  final sink = LocalSummaryNotificationSink();
  unawaited(
    sink.initialize(
      onAction: (action) => handleSummaryNotificationAction(ref, action),
    ),
  );
  ref.onDispose(sink.dispose);
  return sink;
});

/// 主 isolate 收到汇总通知动作后的分发。
///
/// - “打开”（点击通知主体）：向应用外壳发出打开下载管理页的请求，
///   外壳监听 [downloadOpenRequestProvider] 后跳转；
/// - “暂停全部 / 继续全部”：交给下载管理器，与页面上的按钮行为一致。
///   这两个动作当前配置为 `showsUserInterface: false`，实际由后台 isolate
///   （见 `summaryNotificationActionBackground`）处理；这里仍然保留分发，
///   以便将来改为拉起界面时无需额外改动。
void handleSummaryNotificationAction(Ref ref, String action) {
  if (!ref.mounted) return;
  switch (action) {
    case SummaryNotificationAction.pauseAll:
      unawaited(ref.read(downloadManagerProvider.notifier).pauseAll());
    case SummaryNotificationAction.resumeAll:
      unawaited(ref.read(downloadManagerProvider.notifier).resumeAll());
    case SummaryNotificationAction.open:
      ref.read(downloadOpenRequestRelayProvider).request(const DownloadOpenRequest());
    default:
      debugPrint('收到未知的下载通知动作：$action');
  }
}

/// 汇总通知同步：状态每次变化后刷新通知栏中的“已完成 X / 总计 Y”与暂停 / 继续动作。
mixin _DownloadSummaryNotification on Notifier<DownloadManagerState> {
  void _syncSummaryNotification() {
    // 容器销毁后到达的延迟回调不再触碰 Provider
    if (!ref.mounted) return;
    final sink = ref.read(summaryNotificationSinkProvider);
    final content = contentOf(state);
    if (content == null) {
      unawaited(DownloadManager._quietly(sink.cancel(), '撤销下载汇总通知'));
      return;
    }
    unawaited(DownloadManager._quietly(sink.show(content), '更新下载汇总通知'));
  }
}
