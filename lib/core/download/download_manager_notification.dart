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
/// - “继续全部”配置为 `showsUserInterface: true`（会拉起 App），交给下载管理器，
///   与页面上的按钮行为一致；
/// - “暂停全部”配置为 `showsUserInterface: false`，实际由后台 isolate
///   （见 `summaryNotificationActionBackground`）直接操作下载器，主 isolate 通过
///   后端的状态事件感知结果；这里仍然保留分发，以便将来改为拉起界面时无需额外改动。
///
/// 下载管理器的操作都等待启动恢复完成后再执行，见 [_afterRestore]。
void handleSummaryNotificationAction(Ref ref, String action) {
  if (!ref.mounted) return;
  switch (action) {
    case SummaryNotificationAction.pauseAll:
      unawaited(_afterRestore(ref, (manager) => manager.pauseAll()));
    case SummaryNotificationAction.resumeAll:
      unawaited(_afterRestore(ref, (manager) => manager.resumeAll()));
    case SummaryNotificationAction.open:
      ref.read(downloadOpenRequestRelayProvider).request(const DownloadOpenRequest());
    default:
      debugPrint('收到未知的下载通知动作：$action');
  }
}

/// 等下载管理器恢复完成后再执行通知栏动作。
///
/// App 被通知冷启动时，恢复流程可能还在进行：它会把上次中断的任务标记为“已暂停”并让
/// 后端暂停全部任务。此时若立刻“继续全部”，刚继续的任务会被恢复流程重新暂停。
/// 恢复失败时任务列表可能为空，动作照常执行即可。
Future<void> _afterRestore(
  Ref ref,
  Future<void> Function(DownloadManager manager) action,
) async {
  final manager = ref.read(downloadManagerProvider.notifier);
  try {
    await manager.ready;
  } catch (error) {
    debugPrint('下载任务恢复失败，通知栏动作继续执行：$error');
  }
  if (!ref.mounted) return;
  await action(manager);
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
