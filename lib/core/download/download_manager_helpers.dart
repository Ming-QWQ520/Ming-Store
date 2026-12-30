part of 'download_manager.dart';

/// 持久化、文件清理与地址包装等辅助。
mixin _DownloadHelpers on Notifier<DownloadManagerState> {
  // 以下成员由 DownloadManager 提供
  DownloadTaskStore? get _store;

  /// 把任务写入数据库；失败只记录日志，内存状态不受影响。
  ///
  /// 恢复完成前 [_store] 尚未建立，此时写入会被跳过，任务由恢复流程合并落库。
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

  /// 删除本地文件；文件不存在视为成功，其他文件系统错误只记录日志。
  ///
  /// 同时作为 [_DownloadFinalization] 所依赖的 `_deleteFile` 的实现。
  Future<void> _deleteFile(String? path) async {
    if (path == null) return;
    try {
      final file = File(path);
      if (await file.exists()) await file.delete();
    } on FileSystemException catch (error) {
      debugPrint('删除文件失败：$path $error');
    }
  }

  /// 按设置决定是否经 gh-proxy 加速。
  String _proxiedUrl(String url) =>
      GhProxy.wrap(url, enabled: ref.read(useGhProxyProvider));

  /// 查找同一地址对应的进行中任务。
  DownloadTaskInfo? _firstActiveTaskFor(String url) {
    for (final task in state.tasks) {
      if (task.url == url && task.isActive) return task;
    }
    return null;
  }

  /// 查找同一地址对应的已暂停任务（再次下载同一文件时直接继续它）。
  DownloadTaskInfo? _firstPausedTaskFor(String url) {
    for (final task in state.tasks) {
      if (task.url == url && task.status == DownloadStatus.paused) return task;
    }
    return null;
  }

  String? _normalizeHash(String? hash) {
    if (hash == null) return null;
    final cleaned = hash.trim().toLowerCase();
    return cleaned.isEmpty ? null : cleaned;
  }

  /// 生成不与现有任务冲突的本地文件名。
  ///
  /// 本地文件名由 owner/repo/tag/文件名清洗而来；不同来源清洗后同名时追加短哈希区分。
  String _resolveLocalFileName({
    required String owner,
    required String repo,
    required String releaseTag,
    required String fileName,
  }) {
    final base = DownloadStorage.storageFileName(
      owner: owner,
      repo: repo,
      releaseTag: releaseTag,
      fileName: fileName,
    );
    final key = '$owner/$repo/$releaseTag/$fileName';
    final conflicts = state.tasks.any((t) {
      final localPath = t.localPath;
      if (localPath == null || p.basename(localPath) != base) return false;
      return '${t.owner}/${t.repo}/${t.releaseTag}/${t.fileName}' != key;
    });
    if (!conflicts) return base;
    return DownloadStorage.withShortHash(base, key);
  }
}
