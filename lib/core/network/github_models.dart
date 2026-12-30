/// GitHub REST API 领域模型（显式类型解析，不向 UI 泄漏原始 JSON）。
///
/// 解析原则：字段缺失或类型不符时使用安全默认值，避免单个字段导致整页白屏。
library;

Object? _at(Map<String, Object?> json, String key) => json[key];

String _str(Object? value, [String fallback = '']) {
  if (value is String) return value;
  if (value is num) return value.toString();
  if (value is bool) return value.toString();
  return fallback;
}

int _int(Object? value, [int fallback = 0]) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value) ?? fallback;
  return fallback;
}

bool _bool(Object? value, [bool fallback = false]) {
  if (value is bool) return value;
  return fallback;
}

DateTime? _date(Object? value) {
  if (value is String && value.isNotEmpty) return DateTime.tryParse(value);
  return null;
}

List<T> _list<T>(Object? value, T Function(Map<String, Object?>) fromJson) {
  if (value is! List) return <T>[];
  final result = <T>[];
  for (final item in value) {
    if (item is Map<String, Object?>) {
      result.add(fromJson(item));
    } else if (item is Map) {
      result.add(fromJson(Map<String, Object?>.from(item)));
    }
  }
  return result;
}

Map<String, Object?> _map(Object? value) {
  if (value is Map<String, Object?>) return value;
  if (value is Map) return Map<String, Object?>.from(value);
  return <String, Object?>{};
}

/// GitHub 用户 / 组织。
class GitHubUser {
  const GitHubUser({
    required this.login,
    required this.avatarUrl,
    required this.htmlUrl,
    required this.type,
    required this.id,
  });

  /// API 未返回用户信息（如已删除账号）时的占位。
  const GitHubUser.empty()
      : id = 0,
        login = '',
        avatarUrl = '',
        htmlUrl = '',
        type = 'User';

  factory GitHubUser.fromJson(Map<String, Object?> json) => GitHubUser(
    id: _int(_at(json, 'id')),
    login: _str(_at(json, 'login')),
    avatarUrl: _str(_at(json, 'avatar_url')),
    htmlUrl: _str(_at(json, 'html_url')),
    type: _str(_at(json, 'type'), 'User'),
  );

  final int id;
  final String login;
  final String avatarUrl;
  final String htmlUrl;

  /// `User` 或 `Organization`。
  final String type;

  bool get isOrganization => type == 'Organization';
}

/// 仓库许可证。
class GitHubLicense {
  const GitHubLicense({required this.key, required this.name, required this.spdxId});

  factory GitHubLicense.fromJson(Map<String, Object?> json) => GitHubLicense(
    key: _str(_at(json, 'key')),
    name: _str(_at(json, 'name')),
    spdxId: _str(_at(json, 'spdx_id')),
  );

  factory GitHubLicense.empty() => const GitHubLicense(key: '', name: '', spdxId: '');

  final String key;
  final String name;
  final String spdxId;

  /// 优先展示 SPDX 标识（如 MIT、GPL-3.0）。
  String get displayName => spdxId.isNotEmpty ? spdxId : name;

  bool get isEmpty => key.isEmpty && name.isEmpty;
}

/// 仓库信息（搜索结果 / 仓库详情共用）。
class GitHubRepo {
  const GitHubRepo({
    required this.id,
    required this.name,
    required this.fullName,
    required this.owner,
    required this.description,
    required this.htmlUrl,
    required this.language,
    required this.stargazersCount,
    required this.watchersCount,
    required this.forksCount,
    required this.openIssuesCount,
    required this.topics,
    required this.defaultBranch,
    required this.license,
    required this.createdAt,
    required this.updatedAt,
    required this.pushedAt,
    required this.archived,
    required this.isFork,
    required this.hasIssues,
  });

  factory GitHubRepo.fromJson(Map<String, Object?> json) {
    final owner = GitHubUser.fromJson(_map(_at(json, 'owner')));
    final licenseJson = _at(json, 'license');
    return GitHubRepo(
      id: _int(_at(json, 'id')),
      name: _str(_at(json, 'name')),
      fullName: _str(_at(json, 'full_name')),
      owner: owner,
      description: _str(_at(json, 'description')),
      htmlUrl: _str(_at(json, 'html_url')),
      language: _str(_at(json, 'language')),
      stargazersCount: _int(_at(json, 'stargazers_count')),
      watchersCount: _int(_at(json, 'watchers_count')),
      forksCount: _int(_at(json, 'forks_count')),
      openIssuesCount: _int(_at(json, 'open_issues_count')),
      topics: _stringList(_at(json, 'topics')),
      defaultBranch: _str(_at(json, 'default_branch'), 'main'),
      license: licenseJson == null
          ? GitHubLicense.empty()
          : GitHubLicense.fromJson(_map(licenseJson)),
      createdAt: _date(_at(json, 'created_at')),
      updatedAt: _date(_at(json, 'updated_at')),
      pushedAt: _date(_at(json, 'pushed_at')),
      archived: _bool(_at(json, 'archived')),
      isFork: _bool(_at(json, 'fork')),
      hasIssues: _bool(_at(json, 'has_issues'), true),
    );
  }

  /// topics 字段为纯字符串数组。
  static List<String> _stringList(Object? value) {
    if (value is! List) return <String>[];
    return value.whereType<String>().toList(growable: false);
  }

  final int id;
  final String name;
  final String fullName;

  /// `owner/repo`。
  final GitHubUser owner;
  final String description;
  final String htmlUrl;
  final String language;
  final int stargazersCount;

  /// watchers 数量（GitHub REST 中 subscribers_count 为关注者，watchers_count 等于 star 数）。
  final int watchersCount;
  final int forksCount;
  final int openIssuesCount;
  final List<String> topics;
  final String defaultBranch;
  final GitHubLicense license;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final DateTime? pushedAt;
  final bool archived;
  final bool isFork;
  final bool hasIssues;

  String get ownerLogin => owner.login;
  String get avatarUrl => owner.avatarUrl;
}

/// 议题 / 拉取请求标签。
class GitHubLabel {
  const GitHubLabel({required this.name, required this.color, required this.description});

  factory GitHubLabel.fromJson(Map<String, Object?> json) => GitHubLabel(
    name: _str(_at(json, 'name')),
    color: _str(_at(json, 'color')),
    description: _str(_at(json, 'description')),
  );

  final String name;

  /// 六位十六进制颜色（无 `#`）。
  final String color;
  final String description;
}

/// 议题 / 拉取请求（共用结构，通过 [isPullRequest] 区分）。
class GitHubIssue {
  const GitHubIssue({
    required this.id,
    required this.number,
    required this.title,
    required this.body,
    required this.state,
    required this.user,
    required this.labels,
    required this.createdAt,
    required this.updatedAt,
    required this.closedAt,
    required this.htmlUrl,
    required this.commentsCount,
    required this.isPullRequest,
    required this.authorAssociation,
  });

  factory GitHubIssue.fromJson(Map<String, Object?> json) {
    final userJson = _at(json, 'user');
    return GitHubIssue(
      id: _int(_at(json, 'id')),
      number: _int(_at(json, 'number')),
      title: _str(_at(json, 'title')),
      body: _str(_at(json, 'body')),
      state: _str(_at(json, 'state'), 'open'),
      user: userJson == null ? GitHubUser.empty() : GitHubUser.fromJson(_map(userJson)),
      labels: _list<GitHubLabel>(_at(json, 'labels'), GitHubLabel.fromJson),
      createdAt: _date(_at(json, 'created_at')),
      updatedAt: _date(_at(json, 'updated_at')),
      closedAt: _date(_at(json, 'closed_at')),
      htmlUrl: _str(_at(json, 'html_url')),
      commentsCount: _int(_at(json, 'comments')),
      isPullRequest: _at(json, 'pull_request') != null,
      authorAssociation: _str(_at(json, 'author_association')),
    );
  }

  final int id;
  final int number;
  final String title;
  final String body;

  /// `open` / `closed`。
  final String state;
  final GitHubUser user;
  final List<GitHubLabel> labels;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final DateTime? closedAt;
  final String htmlUrl;
  final int commentsCount;
  final bool isPullRequest;

  /// 作者与仓库的关系（OWNER / MEMBER / CONTRIBUTOR / NONE 等）。
  final String authorAssociation;

  bool get isOpen => state == 'open';
  bool get isClosed => !isOpen;
}

/// 评论。
class GitHubComment {
  const GitHubComment({
    required this.id,
    required this.user,
    required this.body,
    required this.createdAt,
    required this.updatedAt,
    required this.htmlUrl,
    required this.authorAssociation,
  });

  factory GitHubComment.fromJson(Map<String, Object?> json) {
    final userJson = _at(json, 'user');
    return GitHubComment(
      id: _int(_at(json, 'id')),
      user: userJson == null ? GitHubUser.empty() : GitHubUser.fromJson(_map(userJson)),
      body: _str(_at(json, 'body')),
      createdAt: _date(_at(json, 'created_at')),
      updatedAt: _date(_at(json, 'updated_at')),
      htmlUrl: _str(_at(json, 'html_url')),
      authorAssociation: _str(_at(json, 'author_association')),
    );
  }

  final int id;
  final GitHubUser user;
  final String body;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final String htmlUrl;
  final String authorAssociation;
}

/// 拉取请求中的变更文件。
class PullRequestFile {
  const PullRequestFile({
    required this.filename,
    required this.status,
    required this.additions,
    required this.deletions,
    required this.changes,
    required this.sha,
    required this.blobUrl,
  });

  factory PullRequestFile.fromJson(Map<String, Object?> json) => PullRequestFile(
    filename: _str(_at(json, 'filename')),
    status: _str(_at(json, 'status')),
    additions: _int(_at(json, 'additions')),
    deletions: _int(_at(json, 'deletions')),
    changes: _int(_at(json, 'changes')),
    sha: _str(_at(json, 'sha')),
    blobUrl: _str(_at(json, 'blob_url')),
  );

  final String filename;

  /// `added` / `removed` / `modified` / `renamed` / `copied` / `changed` / `unchanged`。
  final String status;
  final int additions;
  final int deletions;
  final int changes;
  final String sha;
  final String blobUrl;
}

/// Actions 工作流运行记录。
class WorkflowRun {
  const WorkflowRun({
    required this.id,
    required this.name,
    required this.workflowId,
    required this.status,
    required this.conclusion,
    required this.headBranch,
    required this.event,
    required this.createdAt,
    required this.updatedAt,
    required this.runStartedAt,
    required this.htmlUrl,
    required this.displayTitle,
    required this.actor,
  });

  factory WorkflowRun.fromJson(Map<String, Object?> json) {
    final actor = _at(json, 'actor');
    return WorkflowRun(
      id: _int(_at(json, 'id')),
      name: _str(_at(json, 'name')),
      workflowId: _int(_at(json, 'workflow_id')),
      status: _str(_at(json, 'status')),
      conclusion: _str(_at(json, 'conclusion')),
      headBranch: _str(_at(json, 'head_branch')),
      event: _str(_at(json, 'event')),
      createdAt: _date(_at(json, 'created_at')),
      updatedAt: _date(_at(json, 'updated_at')),
      runStartedAt: _date(_at(json, 'run_started_at')),
      htmlUrl: _str(_at(json, 'html_url')),
      displayTitle: _str(_at(json, 'display_title')),
      actor: actor == null ? GitHubUser.empty() : GitHubUser.fromJson(_map(actor)),
    );
  }

  final int id;
  final String name;
  final int workflowId;

  /// `queued` / `in_progress` / `completed` / `waiting` / `requested` / `pending`。
  final String status;

  /// `success` / `failure` / `cancelled` / `skipped` / `timed_out` / `neutral` / ``（未完成）。
  final String conclusion;
  final String headBranch;
  final String event;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final DateTime? runStartedAt;
  final String htmlUrl;
  final String displayTitle;
  final GitHubUser actor;

  bool get isCompleted => status == 'completed';
  bool get isSuccess => isCompleted && conclusion == 'success';
  bool get isFailure =>
      isCompleted && (conclusion == 'failure' || conclusion == 'timed_out');
  bool get isRunning => !isCompleted;

  /// 运行时长：优先 started→updated，缺失时退回 created→updated。
  Duration? get duration {
    final start = runStartedAt ?? createdAt;
    final end = updatedAt;
    if (start == null || end == null) return null;
    final d = end.difference(start);
    return d.isNegative ? null : d;
  }
}

/// Actions 运行中的单个 Job。
class WorkflowJob {
  const WorkflowJob({
    required this.id,
    required this.name,
    required this.status,
    required this.conclusion,
    required this.startedAt,
    required this.completedAt,
    required this.htmlUrl,
    required this.runId,
  });

  factory WorkflowJob.fromJson(Map<String, Object?> json) => WorkflowJob(
    id: _int(_at(json, 'id')),
    name: _str(_at(json, 'name')),
    status: _str(_at(json, 'status')),
    conclusion: _str(_at(json, 'conclusion')),
    startedAt: _date(_at(json, 'started_at')),
    completedAt: _date(_at(json, 'completed_at')),
    htmlUrl: _str(_at(json, 'html_url')),
    runId: _int(_at(json, 'run_id')),
  );

  final int id;
  final String name;
  final String status;
  final String conclusion;
  final DateTime? startedAt;
  final DateTime? completedAt;
  final String htmlUrl;
  final int runId;
}

/// Git 提交中的作者 / 提交者信息（可能没有 GitHub 账号）。
class GitCommitAuthor {
  const GitCommitAuthor({
    required this.name,
    required this.email,
    required this.date,
  });

  factory GitCommitAuthor.fromJson(Map<String, Object?> json) => GitCommitAuthor(
    name: _str(_at(json, 'name')),
    email: _str(_at(json, 'email')),
    date: _date(_at(json, 'date')),
  );

  factory GitCommitAuthor.empty() =>
      const GitCommitAuthor(name: '', email: '', date: null);

  final String name;
  final String email;
  final DateTime? date;
}

/// 提交列表项（GET /repos/{owner}/{repo}/commits）。
class GitHubCommit {
  const GitHubCommit({
    required this.sha,
    required this.message,
    required this.author,
    required this.committer,
    required this.commitAuthor,
    required this.commitCommitter,
    required this.htmlUrl,
  });

  factory GitHubCommit.fromJson(Map<String, Object?> json) {
    final commit = _map(_at(json, 'commit'));
    final authorJson = _at(json, 'author');
    final committerJson = _at(json, 'committer');
    final author = _map(_at(commit, 'author'));
    final committer = _map(_at(commit, 'committer'));
    return GitHubCommit(
      sha: _str(_at(json, 'sha')),
      message: _str(_at(commit, 'message')),
      author: authorJson == null ? GitHubUser.empty() : GitHubUser.fromJson(_map(authorJson)),
      committer: committerJson == null
          ? GitHubUser.empty()
          : GitHubUser.fromJson(_map(committerJson)),
      commitAuthor: GitCommitAuthor.fromJson(author),
      commitCommitter: GitCommitAuthor.fromJson(committer),
      htmlUrl: _str(_at(json, 'html_url')),
    );
  }

  final String sha;
  final String message;

  /// 关联的 GitHub 账号（可能为空用户）。
  final GitHubUser author;
  final GitHubUser committer;
  final GitCommitAuthor commitAuthor;
  final GitCommitAuthor commitCommitter;
  final String htmlUrl;

  String get shortSha => sha.length > 7 ? sha.substring(0, 7) : sha;

  /// 提交标题（首行）。
  String get title => message.split('\n').first;

  DateTime? get date => commitCommitter.date ?? commitAuthor.date;
}

/// 提交中的文件变更。
class CommitFile {
  const CommitFile({
    required this.filename,
    required this.status,
    required this.additions,
    required this.deletions,
    required this.changes,
    required this.patch,
    required this.blobUrl,
  });

  factory CommitFile.fromJson(Map<String, Object?> json) => CommitFile(
    filename: _str(_at(json, 'filename')),
    status: _str(_at(json, 'status')),
    additions: _int(_at(json, 'additions')),
    deletions: _int(_at(json, 'deletions')),
    changes: _int(_at(json, 'changes')),
    patch: _str(_at(json, 'patch')),
    blobUrl: _str(_at(json, 'blob_url')),
  );

  final String filename;
  final String status;
  final int additions;
  final int deletions;
  final int changes;

  /// 统一 diff 片段（二进制 / 过大文件为空）。
  final String patch;
  final String blobUrl;
}

/// 提交详情（GET /repos/{owner}/{repo}/commits/{sha}）。
class CommitDetail {
  const CommitDetail({
    required this.commit,
    required this.statsAdditions,
    required this.statsDeletions,
    required this.statsTotal,
    required this.files,
  });

  factory CommitDetail.fromJson(Map<String, Object?> json) {
    final stats = _map(_at(json, 'stats'));
    return CommitDetail(
      commit: GitHubCommit.fromJson(json),
      statsAdditions: _int(_at(stats, 'additions')),
      statsDeletions: _int(_at(stats, 'deletions')),
      statsTotal: _int(_at(stats, 'total')),
      files: _list<CommitFile>(_at(json, 'files'), CommitFile.fromJson),
    );
  }

  final GitHubCommit commit;
  final int statsAdditions;
  final int statsDeletions;
  final int statsTotal;
  final List<CommitFile> files;
}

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
