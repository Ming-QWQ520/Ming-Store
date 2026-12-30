part of 'github_models.dart';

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
