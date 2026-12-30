import 'package:flutter/widgets.dart';
import 'package:ming_store/core/download/download_manager.dart';
import 'package:ming_store/core/download/download_models.dart';

/// 用固定状态构建的下载管理器：记录方法调用，不触碰数据库与下载后端。
class FakeDownloadManager extends DownloadManager {
  FakeDownloadManager(this.initialState);

  DownloadManagerState initialState;
  final List<String> calls = [];

  @override
  DownloadManagerState build() => initialState;

  /// 测试中直接替换状态，用于触发页面的监听器（例如安装提示）。
  void emit(DownloadManagerState next) => state = next;

  @override
  Future<String> enqueue({
    required String owner,
    required String repo,
    required String url,
    required String fileName,
    String releaseTag = '',
    bool isApk = false,
    String? expectedSha256,
  }) async {
    calls.add('enqueue:$owner/$repo/$fileName@$releaseTag:$expectedSha256');
    return 'fake-$fileName';
  }

  @override
  Future<void> pause(String id) async => calls.add('pause:$id');

  @override
  Future<void> resume(String id) async => calls.add('resume:$id');

  @override
  Future<void> cancel(String id) async => calls.add('cancel:$id');

  @override
  Future<void> retry(String id) async => calls.add('retry:$id');

  @override
  Future<void> discard(String id) async => calls.add('discard:$id');

  @override
  Future<void> pauseAll() async => calls.add('pauseAll');

  @override
  Future<void> resumeAll() async => calls.add('resumeAll');

  @override
  Future<void> clearCompleted() async => calls.add('clearCompleted');

  @override
  Future<void> markInstallPrompted(String id) async => calls.add('markInstallPrompted:$id');

  /// 与真实实现一致：记录调用并在状态中打上标记，第二次认领返回 false。
  @override
  bool claimInstallPrompt(String id) {
    calls.add('markInstallPrompted:$id');
    final tasks = [
      for (final task in state.tasks)
        if (task.id == id) task.copyWith(installPrompted: true) else task,
    ];
    state = DownloadManagerState(tasks: tasks, serviceRunning: state.serviceRunning);
    return true;
  }

  @override
  Future<void> removeTasksForFile({
    required String owner,
    required String repo,
    required String fileName,
  }) async => calls.add('removeTasksForFile:$owner/$repo/$fileName');
}

/// 把页面放进独立的 Navigator，使对话框（showFloatingDialog）在测试中可用。
///
/// buildTestApp 可能把 child 放在 PrismApp 的 builder 中、Navigator 之外；
/// 无论哪种情况，页面内部的最近 Navigator 都是这一个。
Widget withNavigator(Widget page) {
  return Navigator(
    onGenerateRoute: (settings) => PageRouteBuilder<void>(
      settings: settings,
      pageBuilder: (context, animation, secondaryAnimation) => page,
      transitionDuration: Duration.zero,
      reverseTransitionDuration: Duration.zero,
    ),
  );
}
