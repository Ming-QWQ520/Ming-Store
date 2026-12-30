import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import 'package:ming_store/core/database/library_models.dart';
import 'package:ming_store/core/database/library_repository.dart';
import 'package:ming_store/core/error/app_exception.dart';
import 'package:ming_store/core/network/gh_proxy.dart';
import 'package:ming_store/core/providers/settings_provider.dart';
import 'package:ming_store/core/download/download_backend.dart';
import 'package:ming_store/core/download/download_backend_provider.dart';
import 'package:ming_store/core/download/download_models.dart';
import 'package:ming_store/core/download/download_open_request.dart';
import 'package:ming_store/core/download/download_storage.dart';
import 'package:ming_store/core/download/download_task_store.dart';
import 'package:ming_store/core/download/hash_verifier.dart';
import 'package:ming_store/core/download/l10n/download_strings.dart';
import 'package:ming_store/core/download/local_database_provider.dart';
import 'package:ming_store/core/download/speed_calculator.dart';
import 'package:ming_store/core/download/summary_notification.dart';

part 'download_manager_events.dart';
part 'download_manager_finalize.dart';
part 'download_manager_helpers.dart';
part 'download_manager_notification.dart';
part 'download_manager_restore.dart';

/// 下载管理器：维护全部下载任务的状态、持久化并在完成后写入 Library。
final downloadManagerProvider = NotifierProvider<DownloadManager, DownloadManagerState>(
  DownloadManager.new,
);

/// 恢复状态：从数据库恢复完成前页面显示 loading；失败时提供重试。
final downloadManagerReadyProvider = FutureProvider<void>(
  (ref) => ref.watch(downloadManagerProvider.notifier).ready,
);

/// 下载任务编排。
///
/// 状态来源有两类：用户操作（乐观更新）与后端事件（以事件为准修正）。
/// 任务状态每次变化都会落库；进度只更新内存状态并按 [progressThrottle] 节流。
/// 启动恢复、事件处理与完成收尾分别位于三个 part 文件中；mixin 之间通过 `on`
/// 声明依赖（收尾 ← 事件处理 ← 启动恢复），因此 `with` 的顺序不能随意调换。
/// 状态每次变化后还会把汇总通知（“已完成 X / 总计 Y”与暂停 / 继续动作）同步到通知栏。
class DownloadManager extends Notifier<DownloadManagerState>
    with
        _DownloadFinalization,
        _DownloadEventHandling,
        _DownloadRestore,
        _DownloadHelpers,
        _DownloadSummaryNotification {
  /// 进度更新节流间隔（规范 5.3：500ms）。
  static const Duration progressThrottle = Duration(milliseconds: 500);

  static const Uuid _uuid = Uuid();

  StreamSubscription<DownloadBackendEvent>? _subscription;
  Future<void>? _restoring;
  bool _restored = false;
  DownloadTaskStore? _store;

  /// 最近一次状态的 task 列表。
  ///
  /// Riverpod 禁止在 `onDispose` 回调里读取 `state`，而销毁时要把最新任务列表落库，
  /// 因此每次更新状态时同步维护这份引用，[_dispose] 只读取它。
  List<DownloadTaskInfo> _latestTasks = const [];

  /// 恢复完成前到达的事件先缓存，恢复后再回放。
  final List<DownloadBackendEvent> _bufferedEvents = [];
  final Map<String, SpeedCalculator> _speedCalculators = {};
  @override
  final Map<String, DateTime> _lastProgressAt = {};
  @override
  final Map<String, DownloadTaskInfo> _throttledProgress = {};
  @override
  final Map<String, Timer> _progressTimers = {};

  /// 数据库恢复完成（或失败）后完成；失败后再次读取会重新尝试恢复。
  Future<void> get ready {
    final existing = _restoring;
    if (existing != null) return existing;
    final future = restore();
    _restoring = future;
    unawaited(
      future.then<void>((_) {}, onError: (Object _) {
        // 恢复失败时清掉缓存的 Future，页面的“重试”才能重新触发恢复
        if (identical(_restoring, future)) _restoring = null;
      }),
    );
    return future;
  }

  @override
  DownloadManagerState build() {
    final backend = ref.read(downloadBackendProvider);
    _latestTasks = const [];
    _subscription = backend.events.listen(_onEvent);
    // 回调内只能使用字段，不能读取 state / 调用 ref（Riverpod 的生命周期断言）
    ref.onDispose(_dispose);
    // 尽早恢复任务列表：灵动岛等页面在下载页之前就会读取下载状态
    unawaited(ready);
    return DownloadManagerState.empty;
  }

  // ---------------------------------------------------------------- 公开操作

  /// 入队一个下载任务，返回任务 id。
  ///
  /// [url] 为原始 GitHub 地址，内部按设置决定是否经过 gh-proxy 加速。
  /// 同一地址已有进行中的任务时直接返回该任务 id，避免重复下载。
  Future<String> enqueue({
    required String owner,
    required String repo,
    required String url,
    required String fileName,
    String releaseTag = '',
    bool isApk = false,
    String? expectedSha256,
  }) async {
    final existing = _firstActiveTaskFor(url);
    if (existing != null) return existing.id;

    final backend = ref.read(downloadBackendProvider);
    await backend.requestPermissions();
    final proxiedUrl = _proxiedUrl(url);
    final storage = await ref.read(downloadStorageProvider.future);
    final localFileName = _resolveLocalFileName(
      owner: owner,
      repo: repo,
      releaseTag: releaseTag,
      fileName: fileName,
    );
    final task = DownloadTaskInfo(
      id: _uuid.v4(),
      owner: owner,
      repo: repo,
      url: url,
      fileName: fileName,
      releaseTag: releaseTag,
      isApk: isApk || fileName.toLowerCase().endsWith('.apk'),
      status: DownloadStatus.queued,
      progress: 0,
      downloadedBytes: 0,
      totalBytes: 0,
      speedBytesPerSecond: 0,
      createdAt: DateTime.now(),
      localPath: storage.pathFor(localFileName),
      expectedSha256: _normalizeHash(expectedSha256),
    );
    _setState(DownloadManagerState(tasks: [task, ...state.tasks]));
    await _persist(task);
    await backend.enqueue(task, proxiedUrl);
    return task.id;
  }

  /// 暂停任务（排队中或下载中的任务可暂停）。
  Future<void> pause(String id) async {
    final task = state.taskById(id);
    if (task == null || !task.isActive) return;
    final paused = task.copyWith(status: DownloadStatus.paused, speedBytesPerSecond: 0);
    _speedCalculators.remove(id);
    _replace(paused, persist: true);
    await ref.read(downloadBackendProvider).pause(paused);
  }

  /// 继续已暂停的任务。
  Future<void> resume(String id) async {
    final task = state.taskById(id);
    if (task == null || task.status != DownloadStatus.paused) return;
    final resumed = task.copyWith(
      status: DownloadStatus.queued,
      speedBytesPerSecond: 0,
      clearError: true,
    );
    _replace(resumed, persist: true);
    await ref.read(downloadBackendProvider).resume(resumed, _proxiedUrl(task.url));
  }

  /// 取消任务（保留任务记录，残留的临时文件由下载器清理）。
  Future<void> cancel(String id) async {
    final task = state.taskById(id);
    if (task == null || task.status == DownloadStatus.cancelled) return;
    if (task.status == DownloadStatus.completed) return;
    _speedCalculators.remove(id);
    _replace(
      task.copyWith(
        status: DownloadStatus.cancelled,
        speedBytesPerSecond: 0,
        clearError: true,
      ),
      persist: true,
    );
    await ref.read(downloadBackendProvider).cancel(id);
  }

  /// 重新下载失败或已取消的任务（覆盖同名文件）。
  Future<void> retry(String id) async {
    final task = state.taskById(id);
    if (task == null) return;
    final retryable =
        task.status == DownloadStatus.failed || task.status == DownloadStatus.cancelled;
    if (!retryable) return;
    final retried = task.copyWith(
      status: DownloadStatus.queued,
      progress: 0,
      downloadedBytes: 0,
      speedBytesPerSecond: 0,
      sha256Verified: false,
      installPrompted: false,
      clearError: true,
    );
    _speedCalculators.remove(id);
    _replace(retried, persist: true);
    await ref.read(downloadBackendProvider).retry(retried, _proxiedUrl(task.url));
  }

  /// 放弃失败的任务：删除任务记录与残留文件（仍被 Library 引用的文件除外）。
  Future<void> discard(String id) async {
    final task = state.taskById(id);
    if (task == null) return;
    if (task.isActive) {
      await ref.read(downloadBackendProvider).cancel(id);
    }
    _removeTasks([id]);
    final path = task.localPath;
    if (path == null) return;
    // 同一 Release 重新下载失败时，磁盘上可能仍是已入库的旧文件，不能误删
    final entries = await ref.read(libraryRepositoryProvider).getAll();
    if (entries.any((entry) => entry.localPath == path)) return;
    await _deleteFile(path);
  }

  /// 暂停全部进行中的任务。
  Future<void> pauseAll() async {
    final active = state.activeTasks;
    if (active.isEmpty) return;
    for (final task in active) {
      _speedCalculators.remove(task.id);
      _replace(
        task.copyWith(status: DownloadStatus.paused, speedBytesPerSecond: 0),
        persist: true,
      );
    }
    await ref.read(downloadBackendProvider).pauseAll();
  }

  /// 继续全部已暂停的任务（逐个继续，缺少恢复数据的任务会重新下载）。
  Future<void> resumeAll() async {
    final paused = state.tasks
        .where((t) => t.status == DownloadStatus.paused)
        .map((t) => t.id)
        .toList(growable: false);
    for (final id in paused) {
      await resume(id);
    }
  }

  /// 清除已完成与已取消的任务记录（不删除文件）。
  Future<void> clearCompleted() async {
    final removed = state.tasks
        .where(
          (t) =>
              t.status == DownloadStatus.completed ||
              t.status == DownloadStatus.cancelled,
        )
        .map((t) => t.id)
        .toList(growable: false);
    if (removed.isEmpty) return;
    _removeTasks(removed);
  }

  /// 标记已经弹出过安装提示。
  Future<void> markInstallPrompted(String id) async {
    final task = state.taskById(id);
    if (task == null || task.installPrompted) return;
    _replace(task.copyWith(installPrompted: true), persist: true);
  }

  /// 删除某个文件对应的全部下载任务（Library 删除文件时调用，进行中的任务会被取消）。
  Future<void> removeTasksForFile({
    required String owner,
    required String repo,
    required String fileName,
  }) async {
    final matches = state.tasks
        .where((t) => t.owner == owner && t.repo == repo && t.fileName == fileName)
        .toList(growable: false);
    if (matches.isEmpty) return;
    final backend = ref.read(downloadBackendProvider);
    for (final task in matches.where((t) => t.isActive)) {
      await backend.cancel(task.id);
    }
    _removeTasks(matches.map((t) => t.id));
  }

  // ---------------------------------------------------------------- 状态与持久化

  @override
  void _setState(DownloadManagerState next) {
    _latestTasks = next.tasks;
    state = next.copyWith(serviceRunning: next.tasks.any((t) => t.isActive));
    // 通知栏与界面共用同一份状态，放在节流之后避免高频刷新
    _syncSummaryNotification();
  }

  /// 用新快照替换任务；[persist] 为 true 时同时落库。
  @override
  void _replace(DownloadTaskInfo updated, {bool persist = false}) {
    final index = state.tasks.indexWhere((t) => t.id == updated.id);
    if (index == -1) return;
    final tasks = List<DownloadTaskInfo>.of(state.tasks);
    tasks[index] = updated;
    _setState(state.copyWith(tasks: tasks));
    if (persist) unawaited(_persist(updated));
  }

  /// 后台写库失败只记录日志（例如容器销毁时数据库已关闭），不让异常冒泡为未处理错误。
  static Future<void> _quietly(Future<void> future, String what) async {
    try {
      await future;
    } on Exception catch (error) {
      debugPrint('$what失败：$error');
    }
  }

  /// 把任务标记为失败。
  @override
  void _fail(DownloadTaskInfo task, String message) {
    _speedCalculators.remove(task.id);
    final current = state.taskById(task.id) ?? task;
    _replace(
      current.copyWith(
        status: DownloadStatus.failed,
        error: message,
        speedBytesPerSecond: 0,
      ),
      persist: true,
    );
  }

  void _removeTasks(Iterable<String> ids) {
    final removed = ids.toSet();
    final tasks = state.tasks.where((t) => !removed.contains(t.id)).toList(growable: false);
    _setState(state.copyWith(tasks: tasks));
    final store = _store;
    if (store != null) {
      unawaited(_quietly(store.delete(removed.toList(growable: false)), '删除下载任务记录'));
    }
  }

  Future<void> _persist(DownloadTaskInfo task) async {
    final store = _store;
    if (store == null) return;
    try {
      await store.upsert(task);
    } on Exception catch (error) {
      // 持久化失败不影响内存状态；下次状态变化会再次尝试
      debugPrint('持久化下载任务失败：${task.fileName} $error');
    }
  }

  @override
  Future<void> _deleteFile(String? path) async {
    if (path == null) return;
    try {
      final file = File(path);
      if (await file.exists()) await file.delete();
    } on FileSystemException catch (error) {
      debugPrint('删除文件失败：$path $error');
    }
  }

  void _dispose() {
    _subscription?.cancel();
    _subscription = null;
    for (final timer in _progressTimers.values) {
      timer.cancel();
    }
    _progressTimers.clear();
    _throttledProgress.clear();
    _speedCalculators.clear();
    _bufferedEvents.clear();
    final store = _store;
    if (store != null) {
      unawaited(_quietly(store.upsertAll(_latestTasks), '保存下载任务列表'));
    }
  }
}
