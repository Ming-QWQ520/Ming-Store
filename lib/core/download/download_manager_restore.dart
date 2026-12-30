part of 'download_manager.dart';

/// App 启动时从数据库恢复任务列表，并与下载后端对齐状态。
///
/// 依赖 [_DownloadEventHandling]：恢复期间缓存的事件在恢复完成后通过 `_onEvent` 回放。
mixin _DownloadRestore on Notifier<DownloadManagerState>, _DownloadEventHandling {
  // 以下成员由 DownloadManager 提供；这里只需要写入，读取发生在事件处理 mixin 中
  set _restored(bool value);
  set _store(DownloadTaskStore? store);
  void _setState(DownloadManagerState next);

  /// 从 `download_tasks` 表恢复任务：
  /// - 上次处于 running / queued 的任务标记为 paused（App 重启后需用户手动继续）；
  /// - 处于 verifying 且文件仍在的任务重新校验；
  /// - 恢复期间到达的后端事件先缓存，恢复完成后回放。
  Future<void> restore() async {
    final backend = ref.read(downloadBackendProvider);
    await backend.initialize();
    await backend.configureNotifications(DownloadStrings.notificationText);
    final store = await _openStore();
    final loaded = await store.loadAll();

    final tasks = <DownloadTaskInfo>[];
    final interrupted = <DownloadTaskInfo>[];
    final finalizing = <DownloadTaskInfo>[];
    for (final task in loaded) {
      switch (task.status) {
        case DownloadStatus.completed:
        case DownloadStatus.failed:
        case DownloadStatus.cancelled:
        case DownloadStatus.paused:
          tasks.add(task);
        case DownloadStatus.verifying:
          // 下载已完成但校验被 App 重启打断：文件仍在则重新校验，否则交给用户继续
          if (await _fileExists(task.localPath)) {
            tasks.add(task);
            finalizing.add(task);
          } else {
            tasks.add(_asInterrupted(task, interrupted));
          }
        case DownloadStatus.queued:
        case DownloadStatus.running:
          // App 重启后不自动续传，等待用户确认继续
          tasks.add(_asInterrupted(task, interrupted));
      }
    }
    // 恢复期间（读库之前）新入队的任务只存在于内存中，这里合并进来并补写数据库
    final restoredIds = loaded.map((t) => t.id).toSet();
    final earlyTasks = state.tasks
        .where((t) => !restoredIds.contains(t.id))
        .toList(growable: false);
    tasks.addAll(earlyTasks);
    tasks.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    _store = store;
    _restored = true;
    _setState(DownloadManagerState(tasks: tasks));
    await store.upsertAll([...interrupted, ...earlyTasks]);
    if (interrupted.isNotEmpty) {
      // 让仍在系统队列中运行的下载停下来，与标记的“已暂停”状态保持一致
      await backend.pauseAll();
    }
    _replayBufferedEvents();
    for (final task in finalizing) {
      unawaited(_finalize(task));
    }
  }

  /// 打开数据库并建立任务存储。
  ///
  /// Riverpod 3 会缓存 Provider 抛出的错误：读库失败后若不让 [localDatabaseProvider] 失效，
  /// 页面点击“重试”时只会再次拿到同一个异常，数据库根本没有被重新打开。
  Future<DownloadTaskStore> _openStore() async {
    try {
      final database = await ref.read(localDatabaseProvider.future);
      return DownloadTaskStore(database: database);
    } catch (_) {
      // 容器可能已在此期间销毁，此时不再触碰 ref
      if (ref.mounted) ref.invalidate(localDatabaseProvider);
      rethrow;
    }
  }

  /// 把上次未完成的任务标记为“已暂停”，并登记到需要落库的列表。
  DownloadTaskInfo _asInterrupted(DownloadTaskInfo task, List<DownloadTaskInfo> changed) {
    final paused = task.copyWith(status: DownloadStatus.paused, speedBytesPerSecond: 0);
    changed.add(paused);
    return paused;
  }

  void _replayBufferedEvents() {
    if (_bufferedEvents.isEmpty) return;
    final events = List<DownloadBackendEvent>.of(_bufferedEvents);
    _bufferedEvents.clear();
    for (final event in events) {
      _onEvent(event);
    }
  }

  Future<bool> _fileExists(String? path) async {
    if (path == null) return false;
    try {
      return await File(path).exists();
    } on FileSystemException {
      return false;
    }
  }
}
