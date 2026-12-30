import 'dart:async';

import 'package:ming_store/core/download/download_backend.dart';
import 'package:ming_store/core/download/download_models.dart';

/// 可编程的伪下载后端：记录调用，并由测试显式推送事件。
class FakeDownloadBackend implements DownloadBackend {
  /// 同步广播控制器：`emit*` 返回前事件就已交给监听者。
  ///
  /// 下载管理器对事件何时到达没有任何假设（真实后端经平台通道异步送达），
  /// 这里选择同步送达只是让“推送事件 → 断言状态”的用例不必再等待事件循环。
  final StreamController<DownloadBackendEvent> _controller =
      StreamController<DownloadBackendEvent>.broadcast(sync: true);

  final List<String> enqueued = [];
  final List<String> enqueuedUrls = [];
  final List<String> paused = [];
  final List<String> resumed = [];
  final List<String> cancelled = [];
  final List<String> retried = [];
  int pauseAllCalls = 0;
  int resumeAllCalls = 0;
  int permissionRequests = 0;
  int initializeCalls = 0;

  /// 入队时自动推送的回调（可用于模拟下载器立即开始运行）。
  void Function(DownloadTaskInfo task)? onEnqueue;

  /// 不为 null 时 enqueue 抛出该异常，模拟后端拒绝入队。
  Object? enqueueError;

  /// 不为 null 时 resume 抛出该异常。
  Object? resumeError;

  @override
  Stream<DownloadBackendEvent> get events => _controller.stream;

  @override
  Future<void> initialize() async {
    initializeCalls++;
  }

  @override
  Future<void> configureNotifications(DownloadNotificationText text) async {}

  @override
  Future<void> requestPermissions() async {
    permissionRequests++;
  }

  @override
  Future<void> enqueue(DownloadTaskInfo task, String proxiedUrl) async {
    final error = enqueueError;
    if (error != null) throw error;
    enqueued.add(task.id);
    enqueuedUrls.add(proxiedUrl);
    onEnqueue?.call(task);
  }

  @override
  Future<void> pause(DownloadTaskInfo task) async {
    paused.add(task.id);
  }

  @override
  Future<void> resume(DownloadTaskInfo task, String proxiedUrl) async {
    final error = resumeError;
    if (error != null) throw error;
    resumed.add(task.id);
  }

  @override
  Future<void> cancel(String taskId) async {
    cancelled.add(taskId);
  }

  @override
  Future<void> retry(DownloadTaskInfo task, String proxiedUrl) async {
    retried.add(task.id);
  }

  @override
  Future<void> pauseAll() async {
    pauseAllCalls++;
  }

  @override
  Future<void> resumeAll() async {
    resumeAllCalls++;
  }

  @override
  void dispose() {
    _controller.close();
  }

  // ------------------------------------------------------------------ 事件辅助

  void emit(DownloadBackendEvent event) => _controller.add(event);

  void emitStatus(String taskId, DownloadBackendStatus status, {DownloadFailureReason? reason}) {
    emit(DownloadStatusEvent(taskId: taskId, status: status, failureReason: reason));
  }

  void emitProgress(
    String taskId,
    double progress, {
    int expectedFileSize = -1,
    double? networkSpeedBytesPerSecond,
  }) {
    emit(
      DownloadProgressEvent(
        taskId: taskId,
        progress: progress,
        expectedFileSize: expectedFileSize,
        networkSpeedBytesPerSecond: networkSpeedBytesPerSecond,
      ),
    );
  }
}
