import 'package:ming_store/core/network/github_models.dart';

/// Library 中的一条已下载文件记录。
class LibraryEntry {
  const LibraryEntry({
    required this.id,
    required this.owner,
    required this.repo,
    required this.releaseTag,
    required this.fileName,
    required this.localPath,
    required this.sizeBytes,
    required this.sha256,
    required this.downloadedAt,
    required this.isApk,
    required this.sourceUrl,
  });

  /// 从 sqflite 行映射。
  factory LibraryEntry.fromMap(Map<String, Object?> map) => LibraryEntry(
    id: map['id'] as String? ?? '',
    owner: map['owner'] as String? ?? '',
    repo: map['repo'] as String? ?? '',
    releaseTag: map['release_tag'] as String? ?? '',
    fileName: map['file_name'] as String? ?? '',
    localPath: map['local_path'] as String? ?? '',
    sizeBytes: (map['size_bytes'] as num?)?.toInt() ?? 0,
    sha256: map['sha256'] as String? ?? '',
    downloadedAt: DateTime.tryParse(map['downloaded_at'] as String? ?? '') ??
        DateTime.fromMillisecondsSinceEpoch(0),
    isApk: (map['is_apk'] as num?) == 1,
    sourceUrl: map['source_url'] as String? ?? '',
  );

  /// 生成 ID：owner_repo_file 的安全形式。
  static String makeId(String owner, String repo, String fileName) {
    String safe(String s) => s.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    return '${safe(owner)}__${safe(repo)}__${safe(fileName)}';
  }

  final String id;
  final String owner;
  final String repo;

  /// 下载时所属的 Release tag。
  final String releaseTag;
  final String fileName;

  /// 应用专属目录内的绝对路径。
  final String localPath;
  final int sizeBytes;

  /// 下载完成后计算的 SHA-256。
  final String sha256;
  final DateTime downloadedAt;
  final bool isApk;

  /// 原始 GitHub 下载地址。
  final String sourceUrl;

  String get fullName => '$owner/$repo';

  Map<String, Object?> toMap() => <String, Object?>{
    'id': id,
    'owner': owner,
    'repo': repo,
    'release_tag': releaseTag,
    'file_name': fileName,
    'local_path': localPath,
    'size_bytes': sizeBytes,
    'sha256': sha256,
    'downloaded_at': downloadedAt.toIso8601String(),
    'is_apk': isApk ? 1 : 0,
    'source_url': sourceUrl,
  };
}

/// Library 本地仓库接口。
abstract class LibraryRepository {
  const LibraryRepository();

  Future<List<LibraryEntry>> getAll();

  Future<LibraryEntry?> getById(String id);

  /// 同一仓库（owner/repo）下的全部文件。
  Future<List<LibraryEntry>> getByRepo(String owner, String repo);

  Future<void> upsert(LibraryEntry entry);

  Future<void> deleteById(String id);

  Future<void> deleteByRepo(String owner, String repo);

  Future<void> clear();
}

/// 更新检测结果。
class UpdateCheckResult {
  const UpdateCheckResult({
    required this.owner,
    required this.repo,
    required this.currentTag,
    required this.latestRelease,
    this.error,
  });

  final String owner;
  final String repo;

  /// 本地已有文件所属的 Release tag。
  final String currentTag;

  /// GitHub 最新 Release；获取失败或不存在时为 null。
  final ReleaseInfo? latestRelease;
  final String? error;

  bool get hasUpdate =>
      latestRelease != null &&
      latestRelease!.tagName.isNotEmpty &&
      latestRelease!.tagName != currentTag;

  String? get latestTag => latestRelease?.tagName;
}
