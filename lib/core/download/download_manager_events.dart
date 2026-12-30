part of 'download_manager.dart';

/// 下载后端事件的处理：状态变化直接应用，进度变化按 [DownloadManager.progressThrottle] 节流。
///
/// 依赖 [_DownloadFinalization]：收到 complete 事件后交由 `_finalize` 收尾。
mixin _DownloadEventHandling on Notifier<DownloadManagerState>, _DownloadFinalization {
  // 以下成员由 DownloadManager 提供
  bool get _restored;
  List<DownloadBackendEvent> get _bufferedEvents;
  Map<String, DateTime> get _lastProgressAt;
  Map<String, DownloadTaskInfo> get _throttledProgress;
  Map<String, Timer> get _progressTimers;

  void _onEvent(DownloadBackendEvent event) {
    if (!_restored) {
      _bufferedEvents.add(event);
      return;
    }
    switch (event) {
      case DownloadStatusEvent():
        _handleStatus(event);
      case DownloadProgressEvent():
        _handleProgress(event);
      case DownloadNotificationTapEvent():
        // 通知栏点击由 downloadNotificationTapProvider 处理
        break;
    }
  }

  void _handleStatus(DownloadStatusEvent event) {
    final task = state.taskById(event.taskId);
    if (task == null) {
      debugPrint('收到未知下载任务的状态事件：${event.taskId}');
      return;
    }
    switch (event.status) {
      case DownloadBackendStatus.enqueued:
        _replace(
          task.copyWith(status: DownloadStatus.queued, clearError: true),
          persist: true,
        );
      case DownloadBackendStatus.running:
        _replace(
          task.copyWith(status: DownloadStatus.running, clearError: true),
          persist: true,
        );
      case DownloadBackendStatus.waitingToRetry:
        _replace(
          task.copyWith(status: DownloadStatus.queued, speedBytesPerSecond: 0),
          persist: true,
        );
      case DownloadBackendStatus.paused:
        _speedCalculators.remove(task.id);
        _replace(
          task.copyWith(status: DownloadStatus.paused, speedBytesPerSecond: 0),
          persist: true,
        );
      case DownloadBackendStatus.complete:
        // 收尾进行中或已经结束的任务再次收到 complete（例如启动时回放的后台事件、
        // 重复投递）时不重复校验，避免状态在“已完成”与“校验中”之间来回跳动
        final status = task.status;
        if (status == DownloadStatus.verifying ||
            status == DownloadStatus.completed ||
            status == DownloadStatus.cancelled) {
          return;
        }
        unawaited(_finalize(task));
      case DownloadBackendStatus.failed:
        _fail(
          task,
          DownloadStrings.failedOf(
            event.failureReason,
            httpCode: event.httpStatusCode,
          ),
        );
      case DownloadBackendStatus.notFound:
        _fail(task, DownloadStrings.notFound);
      case DownloadBackendStatus.canceled:
        _speedCalculators.remove(task.id);
        _replace(
          task.copyWith(
            status: DownloadStatus.cancelled,
            speedBytesPerSecond: 0,
            clearError: true,
          ),
          persist: true,
        );
    }
  }

  void _handleProgress(DownloadProgressEvent event) {
    final task = state.taskById(event.taskId);
    if (task == null || !task.isActive || task.status == DownloadStatus.verifying) {
      return;
    }
    final progress = event.progress.clamp(0.0, 1.0).toDouble();
    final hasSize = event.expectedFileSize > 0;
    final downloaded = hasSize
        ? (progress * event.expectedFileSize).round()
        : task.downloadedBytes;
    // 速度由本地采样推算（指数滑动平均）；采样不足时退回下载器估算的速度。
    // 总大小未知时无法从进度推算字节数，本地采样会一直得到 0 并把速度拖向 0，
    // 此时直接采用下载器上报的速度。
    final double? measured;
    if (hasSize) {
      final calculator = _speedCalculators[task.id] ??= SpeedCalculator();
      measured =
          calculator.add(time: DateTime.now(), bytes: downloaded) ??
          event.networkSpeedBytesPerSecond ??
          task.speedBytesPerSecond;
    } else {
      measured = event.networkSpeedBytesPerSecond ?? task.speedBytesPerSecond;
    }
    final updated = task.copyWith(
      status: DownloadStatus.running,
      progress: progress,
      downloadedBytes: downloaded,
      totalBytes: hasSize ? event.expectedFileSize : task.totalBytes,
      speedBytesPerSecond: measured,
    );
    _throttledProgress[task.id] = updated;
    _scheduleProgressFlush(task.id);
  }

  /// 每个任务最多每 [DownloadManager.progressThrottle] 刷新一次进度状态，
  /// 刷新时取这段时间内最新的快照，避免高频重建界面。
  void _scheduleProgressFlush(String id) {
    const throttle = DownloadManager.progressThrottle;
    if (_progressTimers.containsKey(id)) return;
    final last = _lastProgressAt[id];
    final elapsed = last == null ? throttle : DateTime.now().difference(last);
    final wait = throttle - elapsed;
    _progressTimers[id] = Timer(wait.isNegative ? Duration.zero : wait, () {
      _progressTimers.remove(id);
      _lastProgressAt[id] = DateTime.now();
      final pending = _throttledProgress.remove(id);
      if (pending != null && _restored) _replace(pending);
    });
  }
}
