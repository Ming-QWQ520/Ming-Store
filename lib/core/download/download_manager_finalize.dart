part of 'download_manager.dart';

/// 下载完成后的收尾：SHA-256 校验、写入 Library、清理旧版本文件。
///
/// 处于 mixin 依赖链的最底层：事件处理（收到 complete 事件）与启动恢复
/// （重新校验 verifying 状态的任务）都通过 `on` 依赖这里并调用 [_finalize]。
mixin _DownloadFinalization on Notifier<DownloadManagerState> {
  // 以下成员由 DownloadManager 提供
  Map<String, SpeedCalculator> get _speedCalculators;
  void _replace(DownloadTaskInfo updated, {bool persist = false});
  Future<void> _deleteFile(String? path);

  /// 把任务标记为失败（以当前状态为准，保留校验过程中记录的哈希等信息）。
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

  /// 把任务交给后端（入队 / 继续 / 重新下载）；后端抛出异常时把任务标记为失败，
  /// 而不是让它停留在“等待中”等待一个后端并不认识的任务。
  ///
  /// 后端在入队被拒绝时抛出的是 [StateError]（属于 Error），因此这里不限定异常类型。
  Future<void> _dispatch(
    String what,
    DownloadTaskInfo task,
    Future<void> Function() action,
  ) async {
    try {
      await action();
    } catch (error, stackTrace) {
      debugPrint('$what失败：$task $error\n$stackTrace');
      _fail(task, toAppException(error).userMessage);
    }
  }

  /// 下载完成：校验 SHA-256，通过后写入 Library。
  Future<void> _finalize(DownloadTaskInfo snapshot) async {
    final path = snapshot.localPath;
    if (path == null) {
      _fail(snapshot, DownloadStrings.fileMissing);
      return;
    }
    // 取消之后才到达的 complete 事件：保留“已取消”状态，已下载的文件交给用户重试或移除
    if (state.taskById(snapshot.id)?.status == DownloadStatus.cancelled) return;
    _speedCalculators.remove(snapshot.id);
    _replace(
      snapshot.copyWith(
        status: DownloadStatus.verifying,
        progress: 1,
        speedBytesPerSecond: 0,
      ),
      persist: true,
    );
    try {
      final file = File(path);
      if (!await file.exists()) {
        _fail(snapshot, DownloadStrings.fileMissing);
        return;
      }
      final actual = await sha256OfFile(path);
      final task = state.taskById(snapshot.id);
      if (task == null || task.status == DownloadStatus.cancelled) return;
      final expected = task.expectedSha256;
      if (task.needsVerification && !hashEquals(actual, expected!)) {
        await _onHashMismatch(task, expected, actual);
        return;
      }
      final size = await file.length();
      // 校验期间任务可能已被取消或删除，写入前再取一次最新状态
      final current = state.taskById(snapshot.id);
      if (current == null || current.status == DownloadStatus.cancelled) return;
      final completed = current.copyWith(
        status: DownloadStatus.completed,
        progress: 1,
        downloadedBytes: size,
        totalBytes: size,
        speedBytesPerSecond: 0,
        sha256: actual,
        sha256Verified: task.needsVerification,
        clearError: true,
      );
      _replace(completed, persist: true);
      final entry = _toLibraryEntry(completed, size);
      if (entry != null) {
        await _addToLibrary(entry);
      }
    } on Exception catch (error, stackTrace) {
      debugPrint('校验下载文件失败：$error\n$stackTrace');
      _fail(snapshot, toAppException(error).userMessage);
    }
  }

  /// 哈希不匹配：任务失败并保留文件供“重新下载”，绝不写入 Library。
  ///
  /// 正常情况下新版本下载到带 tag 的新路径，旧版本的 Library 记录不受影响；
  /// 只有当不匹配的文件恰好覆盖了 Library 已记录的路径（同一 Release 重新下载时
  /// 上游文件被替换）才移除该记录，避免用户安装未经校验的文件。
  Future<void> _onHashMismatch(
    DownloadTaskInfo task,
    String expected,
    String actual,
  ) async {
    final mismatch = HashMismatchException(expected: expected, actual: actual);
    debugPrint('SHA-256 校验失败：${task.fileName} 期望 $expected 实际 $actual');
    _replace(
      task.copyWith(
        status: DownloadStatus.failed,
        sha256: actual,
        sha256Verified: false,
        error: mismatch.userMessage,
        speedBytesPerSecond: 0,
      ),
      persist: true,
    );
    final repository = ref.read(libraryRepositoryProvider);
    final id = LibraryEntry.makeId(task.owner, task.repo, task.fileName);
    final existing = await repository.getById(id);
    if (existing != null && existing.localPath == task.localPath) {
      await repository.deleteById(id);
      ref.invalidate(libraryEntriesProvider);
    }
  }

  Future<void> _addToLibrary(LibraryEntry entry) async {
    final repository = ref.read(libraryRepositoryProvider);
    final previous = await repository.getById(entry.id);
    await repository.upsert(entry);
    ref.invalidate(libraryEntriesProvider);
    // 新版本入库后清理旧版本文件，避免留下无法在 Library 中看到的孤儿文件
    final previousPath = previous?.localPath;
    if (previousPath != null && previousPath != entry.localPath) {
      await _deleteFile(previousPath);
    }
  }

  /// 下载任务转换为 Library 条目。
  LibraryEntry? _toLibraryEntry(DownloadTaskInfo task, int size) {
    final localPath = task.localPath;
    final sha256 = task.sha256;
    if (localPath == null || sha256 == null) return null;
    return LibraryEntry(
      id: LibraryEntry.makeId(task.owner, task.repo, task.fileName),
      owner: task.owner,
      repo: task.repo,
      releaseTag: task.releaseTag,
      fileName: task.fileName,
      localPath: localPath,
      sizeBytes: size,
      sha256: sha256,
      downloadedAt: DateTime.now(),
      isApk: task.isApk,
      sourceUrl: task.url,
    );
  }
}
