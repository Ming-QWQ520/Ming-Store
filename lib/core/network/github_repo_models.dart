part of 'github_models.dart';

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
