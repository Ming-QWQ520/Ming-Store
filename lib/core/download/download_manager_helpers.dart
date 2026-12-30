part of 'download_manager.dart';

/// 地址包装与本地文件命名等纯计算辅助。
mixin _DownloadHelpers on Notifier<DownloadManagerState> {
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
