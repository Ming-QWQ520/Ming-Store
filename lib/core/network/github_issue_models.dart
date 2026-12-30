part of 'github_models.dart';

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
