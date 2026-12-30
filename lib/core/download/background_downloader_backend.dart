import 'dart:async';

import 'package:background_downloader/background_downloader.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import 'package:ming_store/core/download/download_backend.dart';
import 'package:ming_store/core/download/download_models.dart';
import 'package:ming_store/core/download/download_storage.dart';

/// 基于 background_downloader 的下载后端。
///
/// 所有任务归入 [group] 组并注册组回调，因此不会占用插件全局的 `updates`
/// 单订阅流；任务 id 同时写入 [DownloadTask.taskId] 与 `metaData`，便于原生侧排查。
class BackgroundDownloaderBackend implements DownloadBackend {
  BackgroundDownloaderBackend({FileDownloader? downloader})
    : _downloader = downloader ?? FileDownloader();

  /// 任务组名，通知配置与暂停/继续都按组生效。
  static const String group = 'ming_store';

  /// 网络抖动时的自动重试次数。
  static const int retries = 2;

  final FileDownloader _downloader;
  final StreamController<DownloadBackendEvent> _controller =
      StreamController<DownloadBackendEvent>.broadcast();
  bool _initialized = false;
  bool _disposed = false;

  @override
  Stream<DownloadBackendEvent> get events => _controller.stream;

  @override
  Future<void> initialize() async {
    if (_initialized || _disposed) return;
    _downloader.registerCallbacks(
      group: group,
      taskStatusCallback: _onStatus,
      taskProgressCallback: _onProgress,
      taskNotificationTapCallback: _onNotificationTap,
    );
    // 前台服务让下载不受 WorkManager 的 9 分钟限制，并在切后台/锁屏后继续；
    // 前台模式要求配置了 running 通知，见 [configureNotifications]。
    final results = await _downloader.configure(
      globalConfig: const [(Config.requestTimeout, Duration(seconds: 30))],
      androidConfig: const [(Config.runInForeground, true)],
    );
    for (final (type, message) in results) {
      if (message.isNotEmpty) {
        debugPrint('background_downloader 配置 $type：$message');
      }
    }
    // 取回 App 在后台或被杀期间产生、尚未送达的状态与进度更新
    await _downloader.start(doTrackTasks: false);
    _initialized = true;
  }

  @override
  Future<void> configureNotifications(DownloadNotificationText text) async {
    // 配置了 paused 通知后，运行中的通知会显示“暂停”按钮，暂停后显示“继续”按钮；
    // 每个任务一条通知，展示文件名、百分比与速度，并提供暂停/继续/取消操作。
    _downloader.configureNotificationForGroup(
      group,
      running: TaskNotification(text.runningTitle, text.runningBody),
      complete: TaskNotification(text.completeTitle, text.completeBody),
      paused: TaskNotification(text.pausedTitle, text.pausedBody),
      error: TaskNotification(text.errorTitle, text.errorBody),
      progressBar: true,
    );
  }

  @override
  Future<void> requestPermissions() async {
    try {
      const type = PermissionType.notifications;
      final permissions = _downloader.permissions;
      final status = await permissions.status(type);
      if (status == PermissionStatus.granted) return;
      if (await permissions.shouldShowRationale(type)) {
        // 没有权限时只是不显示通知，下载本身不受影响
        debugPrint('通知权限尚未授予，下载进度将不会显示在通知栏');
      }
      final result = await permissions.request(type);
      debugPrint('通知权限申请结果：$result');
    } on Exception catch (error) {
      // 权限申请依赖 Activity；失败时静默降级为无通知下载
      debugPrint('申请通知权限失败：$error');
    }
  }

  @override
  Future<void> enqueue(DownloadTaskInfo task, String proxiedUrl) async {
    final ok = await _downloader.enqueue(_toDownloadTask(task, proxiedUrl));
    if (!ok) {
      throw StateError('下载任务入队失败：${task.fileName}');
    }
  }

  @override
  Future<void> pause(DownloadTaskInfo task) async {
    await _downloader.pause(_toDownloadTask(task, task.url));
  }

  @override
  Future<void> resume(DownloadTaskInfo task, String proxiedUrl) async {
    final downloadTask = _toDownloadTask(task, proxiedUrl);
    final resumed = await _downloader.resume(downloadTask);
    if (resumed) return;
    // 没有可恢复的数据（例如临时文件被系统清理）：退化为重新下载
    await _downloader.enqueue(downloadTask);
  }

  @override
  Future<void> cancel(String taskId) async {
    await _downloader.cancelTaskWithId(taskId);
  }

  @override
  Future<void> retry(DownloadTaskInfo task, String proxiedUrl) async {
    final downloadTask = _toDownloadTask(task, proxiedUrl);
    // 优先从断点继续：网络中断失败的任务在后端仍保留着已下载的部分与恢复数据
    //（按 taskId 复用）。先取消会连带删除这些数据，因此只在无法恢复时才取消并重新下载
    //（任务已被取消、文件已下载完成但校验失败等情况）。
    if (await _downloader.resume(downloadTask)) return;
    await _downloader.cancelTaskWithId(task.id);
    await _downloader.enqueue(downloadTask);
  }

  @override
  Future<void> pauseAll() async {
    await _downloader.pauseAll(group: group);
  }

  @override
  Future<void> resumeAll() async {
    await _downloader.resumeAll(group: group);
  }

  @override
  void dispose() {
    _disposed = true;
    _controller.close();
  }

  /// 把应用层任务描述转换为下载器任务。
  DownloadTask _toDownloadTask(DownloadTaskInfo task, String url) {
    final localPath = task.localPath;
    if (localPath == null) {
      throw StateError('下载任务缺少本地路径：${task.fileName}');
    }
    return DownloadTask(
      taskId: task.id,
      url: url,
      filename: p.basename(localPath),
      directory: DownloadStorage.subDirectory,
      baseDirectory: BaseDirectory.applicationDocuments,
      group: group,
      updates: Updates.statusAndProgress,
      allowPause: true,
      retries: retries,
      metaData: task.id,
      displayName: task.fileName,
    );
  }

  void _onStatus(TaskStatusUpdate update) {
    if (_disposed) return;
    final failed = update.status == TaskStatus.failed;
    final exception = update.exception;
    final reason = failed
        ? (_reasonOf(exception) ?? DownloadFailureReason.general)
        : null;
    _controller.add(
      DownloadStatusEvent(
        taskId: update.task.taskId,
        status: switch (update.status) {
          TaskStatus.enqueued => DownloadBackendStatus.enqueued,
          TaskStatus.running => DownloadBackendStatus.running,
          TaskStatus.paused => DownloadBackendStatus.paused,
          TaskStatus.complete => DownloadBackendStatus.complete,
          TaskStatus.failed => DownloadBackendStatus.failed,
          TaskStatus.canceled => DownloadBackendStatus.canceled,
          TaskStatus.notFound => DownloadBackendStatus.notFound,
          TaskStatus.waitingToRetry => DownloadBackendStatus.waitingToRetry,
        },
        failureReason: reason,
        httpStatusCode: exception is TaskHttpException
            ? exception.httpResponseCode
            : null,
      ),
    );
  }

  void _onProgress(TaskProgressUpdate update) {
    if (_disposed) return;
    // 负数进度是状态哨兵值（失败、取消等），状态变化由状态回调负责
    if (update.progress < 0 || update.progress > 1) return;
    _controller.add(
      DownloadProgressEvent(
        taskId: update.task.taskId,
        progress: update.progress,
        expectedFileSize: update.expectedFileSize,
        // 下载器以十进制 MB/s 上报速度，这里换算为字节/秒
        networkSpeedBytesPerSecond: update.hasNetworkSpeed
            ? update.networkSpeed * 1000000
            : null,
      ),
    );
  }

  void _onNotificationTap(Task task, NotificationType notificationType) {
    if (_disposed) return;
    _controller.add(DownloadNotificationTapEvent(taskId: task.taskId));
  }

  DownloadFailureReason? _reasonOf(TaskException? exception) {
    if (exception == null) return null;
    return switch (exception) {
      TaskHttpException() => DownloadFailureReason.http,
      TaskConnectionException() => DownloadFailureReason.connection,
      TaskFileSystemException() => DownloadFailureReason.storage,
      TaskUrlException() => DownloadFailureReason.url,
      TaskResumeException() => DownloadFailureReason.resume,
      _ => DownloadFailureReason.general,
    };
  }
}
