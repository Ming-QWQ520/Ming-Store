part of 'github_models.dart';

/// 仓库内容条目（文件 / 目录 / 子模块）。
class RepoContent {
  const RepoContent({
    required this.name,
    required this.path,
    required this.type,
    required this.size,
    required this.sha,
    required this.htmlUrl,
    required this.downloadUrl,
    required this.content,
    required this.encoding,
  });

  factory RepoContent.fromJson(Map<String, Object?> json) => RepoContent(
    name: _str(_at(json, 'name')),
    path: _str(_at(json, 'path')),
    type: _str(_at(json, 'type')),
    size: _int(_at(json, 'size')),
    sha: _str(_at(json, 'sha')),
    htmlUrl: _str(_at(json, 'html_url')),
    downloadUrl: _str(_at(json, 'download_url')),
    content: _str(_at(json, 'content')),
    encoding: _str(_at(json, 'encoding')),
  );

  final String name;
  final String path;

  /// `file` / `dir` / `submodule` / `symlink`。
  final String type;

  /// 字节数。
  final int size;
  final String sha;
  final String htmlUrl;

  /// 原始文件下载地址（目录为空）。
  final String downloadUrl;

  /// contents API 返回的 base64 内容（文件 ≤1MB 时存在）。
  final String content;
  final String encoding;

  bool get isFile => type == 'file';
  bool get isDir => type == 'dir';
  bool get isSubmodule => type == 'submodule';

  /// 文件扩展名（小写，不含点；无扩展名为空）。
  String get extension {
    final dot = name.lastIndexOf('.');
    if (dot <= 0 || dot == name.length - 1) return '';
    return name.substring(dot + 1).toLowerCase();
  }
}

/// 分支。
class BranchInfo {
  const BranchInfo({required this.name, required this.sha, required this.protected});

  factory BranchInfo.fromJson(Map<String, Object?> json) => BranchInfo(
    name: _str(_at(json, 'name')),
    sha: _str(_at(_map(_at(json, 'commit')), 'sha')),
    protected: _bool(_at(json, 'protected')),
  );

  final String name;
  final String sha;
  final bool protected;
}

/// Release 资产。
class ReleaseAsset {
  const ReleaseAsset({
    required this.id,
    required this.name,
    required this.size,
    required this.downloadUrl,
    required this.contentType,
    required this.createdAt,
    required this.downloadCount,
  });

  factory ReleaseAsset.fromJson(Map<String, Object?> json) => ReleaseAsset(
    id: _int(_at(json, 'id')),
    name: _str(_at(json, 'name')),
    size: _int(_at(json, 'size')),
    downloadUrl: _str(_at(json, 'browser_download_url')),
    contentType: _str(_at(json, 'content_type')),
    createdAt: _date(_at(json, 'created_at')),
    downloadCount: _int(_at(json, 'download_count')),
  );

  final int id;
  final String name;

  /// 字节数。
  final int size;
  final String downloadUrl;
  final String contentType;
  final DateTime? createdAt;
  final int downloadCount;

  bool get isApk => name.toLowerCase().endsWith('.apk');
}

/// Release。
class ReleaseInfo {
  const ReleaseInfo({
    required this.tagName,
    required this.name,
    required this.body,
    required this.htmlUrl,
    required this.publishedAt,
    required this.prerelease,
    required this.draft,
    required this.assets,
  });

  factory ReleaseInfo.fromJson(Map<String, Object?> json) => ReleaseInfo(
    tagName: _str(_at(json, 'tag_name')),
    name: _str(_at(json, 'name')),
    body: _str(_at(json, 'body')),
    htmlUrl: _str(_at(json, 'html_url')),
    publishedAt: _date(_at(json, 'published_at')),
    prerelease: _bool(_at(json, 'prerelease')),
    draft: _bool(_at(json, 'draft')),
    assets: _list<ReleaseAsset>(_at(json, 'assets'), ReleaseAsset.fromJson),
  );

  final String tagName;
  final String name;
  final String body;
  final String htmlUrl;
  final DateTime? publishedAt;
  final bool prerelease;
  final bool draft;
  final List<ReleaseAsset> assets;

  bool get isApkRelease => assets.any((a) => a.isApk);
}

/// 贡献者。
class GitHubContributor {
  const GitHubContributor({required this.user, required this.contributions});

  factory GitHubContributor.fromJson(Map<String, Object?> json) =>
      GitHubContributor(
        user: GitHubUser.fromJson(json),
        contributions: _int(_at(json, 'contributions')),
      );

  final GitHubUser user;
  final int contributions;
}
