import 'dart:convert';

/// 下载任务状态。
enum DownloadStatus {
  /// 已入队，等待开始。
  queued,

  /// 下载中。
  running,

  /// 已暂停。
  paused,

  /// 下载完成，正在计算 SHA-256。
  verifying,

  /// 下载完成且校验通过（或无需校验）。
  completed,

  /// 失败（网络错误 / 哈希不匹配 / 存储失败）。
  failed,

  /// 已取消。
  cancelled;

  String get label => switch (this) {
    DownloadStatus.queued => '等待中',
    DownloadStatus.running => '下载中',
    DownloadStatus.paused => '已暂停',
    DownloadStatus.verifying => '校验中',
    DownloadStatus.completed => '已完成',
    DownloadStatus.failed => '失败',
    DownloadStatus.cancelled => '已取消',
  };
}

/// 下载任务（不可变快照，每次状态变化生成新对象）。
class DownloadTaskInfo {
  const DownloadTaskInfo({
    required this.id,
    required this.owner,
    required this.repo,
    required this.url,
    required this.fileName,
    required this.releaseTag,
    required this.isApk,
    required this.status,
    required this.progress,
    required this.downloadedBytes,
    required this.totalBytes,
    required this.speedBytesPerSecond,
    required this.createdAt,
    this.error,
    this.localPath,
    this.sha256,
    this.expectedSha256,
    this.sha256Verified = false,
    this.installPrompted = false,
  });

  /// 从持久化 JSON 恢复。
  factory DownloadTaskInfo.fromJson(Map<String, Object?> json) => DownloadTaskInfo(
    id: json['id'] as String? ?? '',
    owner: json['owner'] as String? ?? '',
    repo: json['repo'] as String? ?? '',
    url: json['url'] as String? ?? '',
    fileName: json['fileName'] as String? ?? '',
    releaseTag: json['releaseTag'] as String? ?? '',
    isApk: json['isApk'] as bool? ?? false,
    status: DownloadStatus.values.firstWhere(
      (s) => s.name == json['status'],
      orElse: () => DownloadStatus.queued,
    ),
    progress: (json['progress'] as num?)?.toDouble() ?? 0,
    downloadedBytes: (json['downloadedBytes'] as num?)?.toInt() ?? 0,
    totalBytes: (json['totalBytes'] as num?)?.toInt() ?? 0,
    speedBytesPerSecond: (json['speedBytesPerSecond'] as num?)?.toDouble() ?? 0,
    createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
        DateTime.fromMillisecondsSinceEpoch(0),
    error: json['error'] as String?,
    localPath: json['localPath'] as String?,
    sha256: json['sha256'] as String?,
    expectedSha256: json['expectedSha256'] as String?,
    sha256Verified: json['sha256Verified'] as bool? ?? false,
    installPrompted: json['installPrompted'] as bool? ?? false,
  );

  final String id;

  /// 仓库 owner（非仓库文件可为空）。
  final String owner;
  final String repo;

  /// 原始 GitHub 下载地址（未经 gh-proxy 包装）。
  final String url;
  final String fileName;

  /// 所属 Release tag（非 Release 文件为空）。
  final String releaseTag;
  final bool isApk;
  final DownloadStatus status;

  /// 0–1。
  final double progress;
  final int downloadedBytes;

  /// 总字节数；未知时为 0。
  final int totalBytes;

  /// 最近一次采样的瞬时速度（字节/秒）。
  final double speedBytesPerSecond;
  final DateTime createdAt;
  final String? error;
  final String? localPath;
  final String? sha256;

  /// Release 提供的预期 SHA-256（无则为空，表示无需校验）。
  final String? expectedSha256;
  final bool sha256Verified;

  /// 是否已经弹出过「安装」提示。
  final bool installPrompted;

  bool get isActive =>
      status == DownloadStatus.queued ||
      status == DownloadStatus.running ||
      status == DownloadStatus.verifying;

  bool get isFinished =>
      status == DownloadStatus.completed ||
      status == DownloadStatus.failed ||
      status == DownloadStatus.cancelled;

  /// 是否需要哈希校验。
  bool get needsVerification => expectedSha256 != null && expectedSha256!.isNotEmpty;

  /// 校验是否通过：无需校验视为通过。
  bool get isVerified => !needsVerification || sha256Verified;

  int get percent => (progress.clamp(0, 1) * 100).round();

  Map<String, Object?> toJson() => <String, Object?>{
    'id': id,
    'owner': owner,
    'repo': repo,
    'url': url,
    'fileName': fileName,
    'releaseTag': releaseTag,
    'isApk': isApk,
    'status': status.name,
    'progress': progress,
    'downloadedBytes': downloadedBytes,
    'totalBytes': totalBytes,
    'speedBytesPerSecond': speedBytesPerSecond,
    'createdAt': createdAt.toIso8601String(),
    'error': error,
    'localPath': localPath,
    'sha256': sha256,
    'expectedSha256': expectedSha256,
    'sha256Verified': sha256Verified,
    'installPrompted': installPrompted,
  };

  DownloadTaskInfo copyWith({
    String? owner,
    String? repo,
    String? url,
    String? fileName,
    String? releaseTag,
    bool? isApk,
    DownloadStatus? status,
    double? progress,
    int? downloadedBytes,
    int? totalBytes,
    double? speedBytesPerSecond,
    String? error,
    String? localPath,
    String? sha256,
    String? expectedSha256,
    bool? sha256Verified,
    bool? installPrompted,
    bool clearError = false,
  }) => DownloadTaskInfo(
    id: id,
    owner: owner ?? this.owner,
    repo: repo ?? this.repo,
    url: url ?? this.url,
    fileName: fileName ?? this.fileName,
    releaseTag: releaseTag ?? this.releaseTag,
    isApk: isApk ?? this.isApk,
    status: status ?? this.status,
    progress: progress ?? this.progress,
    downloadedBytes: downloadedBytes ?? this.downloadedBytes,
    totalBytes: totalBytes ?? this.totalBytes,
    speedBytesPerSecond: speedBytesPerSecond ?? this.speedBytesPerSecond,
    createdAt: createdAt,
    error: clearError ? null : (error ?? this.error),
    localPath: localPath ?? this.localPath,
    sha256: sha256 ?? this.sha256,
    expectedSha256: expectedSha256 ?? this.expectedSha256,
    sha256Verified: sha256Verified ?? this.sha256Verified,
    installPrompted: installPrompted ?? this.installPrompted,
  );

  /// 用于日志的脱敏描述（不含签名 URL 参数）。
  @override
  String toString() =>
      'DownloadTaskInfo($fileName, ${status.name}, $percent%)';

  static String encodeList(List<DownloadTaskInfo> tasks) =>
      jsonEncode(tasks.map((t) => t.toJson()).toList());

  static List<DownloadTaskInfo> decodeList(String? raw) {
    if (raw == null || raw.isEmpty) return <DownloadTaskInfo>[];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return <DownloadTaskInfo>[];
      return decoded
          .whereType<Map>()
          .map((m) => DownloadTaskInfo.fromJson(Map<String, Object?>.from(m)))
          .toList();
    } on FormatException {
      return <DownloadTaskInfo>[];
    }
  }
}

/// 下载管理器的状态。
class DownloadManagerState {
  const DownloadManagerState({required this.tasks, this.serviceRunning = false});

  static const DownloadManagerState empty =
      DownloadManagerState(tasks: <DownloadTaskInfo>[]);

  final List<DownloadTaskInfo> tasks;

  /// 前台服务是否在运行（有活动任务时为 true）。
  final bool serviceRunning;

  List<DownloadTaskInfo> get activeTasks =>
      tasks.where((t) => t.isActive).toList(growable: false);

  List<DownloadTaskInfo> get completedTasks =>
      tasks.where((t) => t.status == DownloadStatus.completed).toList(growable: false);

  bool get hasActiveTasks => tasks.any((t) => t.isActive);

  /// 全部任务的总进度（0–1）；无任务时为 0。
  double get overallProgress {
    if (tasks.isEmpty) return 0;
    var sum = 0.0;
    for (final task in tasks) {
      if (task.status == DownloadStatus.completed) {
        sum += 1;
      } else {
        sum += task.progress.clamp(0, 1);
      }
    }
    return sum / tasks.length;
  }

  /// 所有活动任务的合计速度（字节/秒）。
  double get totalSpeed =>
      activeTasks.fold(0.0, (sum, t) => sum + t.speedBytesPerSecond);

  int get totalCount => tasks.length;
  int get completedCount => tasks.where((t) => t.status == DownloadStatus.completed).length;

  DownloadTaskInfo? taskById(String id) {
    for (final task in tasks) {
      if (task.id == id) return task;
    }
    return null;
  }

  DownloadManagerState copyWith({
    List<DownloadTaskInfo>? tasks,
    bool? serviceRunning,
  }) => DownloadManagerState(
    tasks: tasks ?? this.tasks,
    serviceRunning: serviceRunning ?? this.serviceRunning,
  );
}
