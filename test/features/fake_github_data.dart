import 'package:ming_store/core/network/github_models.dart';

/// 测试用固定数据的构造函数，供 [FakeGitHubApi] 初始化与各测试直接使用。
///
/// 所有时间都来自传入的 [now]，保证相对时间等断言稳定。

/// 用户：`https://github.com/<login>`。
GitHubUser fakeUser(String login) => GitHubUser(
  id: login.hashCode,
  login: login,
  avatarUrl: '',
  htmlUrl: 'https://github.com/$login',
  type: 'User',
);

/// 仓库：默认分支 main、语言 Dart、2 个 fork、3 个未关闭 issue。
///
/// [description] 为空时使用默认文案 `Description of <name>`。
GitHubRepo fakeRepo(
  String owner,
  String name, {
  required DateTime now,
  String? description,
  int stars = 0,
  String language = 'Dart',
  List<String> topics = const <String>[],
  String defaultBranch = 'main',
  DateTime? pushedAt,
}) => GitHubRepo(
  id: '$owner/$name'.hashCode,
  name: name,
  fullName: '$owner/$name',
  owner: fakeUser(owner),
  description: description ?? 'Description of $name',
  htmlUrl: 'https://github.com/$owner/$name',
  language: language,
  stargazersCount: stars,
  watchersCount: stars,
  forksCount: 2,
  openIssuesCount: 3,
  topics: topics,
  defaultBranch: defaultBranch,
  license: GitHubLicense.empty(),
  createdAt: now,
  updatedAt: now,
  pushedAt: pushedAt ?? now,
  archived: false,
  isFork: false,
  hasIssues: true,
);

/// 仓库内容条目（目录 / 文件）。
RepoContent fakeContent(String name, String path, String type, {int size = 0}) => RepoContent(
  name: name,
  path: path,
  type: type,
  size: size,
  sha: path,
  htmlUrl: 'https://github.com/ming/store/blob/main/$path',
  downloadUrl: type == 'file' ? 'https://raw.githubusercontent.com/ming/store/main/$path' : '',
  content: '',
  encoding: '',
);

/// 未关闭的 issue，编号 1..[count]。
List<GitHubIssue> fakeIssues(DateTime now, {int count = 30}) => <GitHubIssue>[
  for (var index = 1; index <= count; index++)
    GitHubIssue(
      id: index,
      number: index,
      title: 'Issue $index',
      body: 'Body $index',
      state: 'open',
      user: fakeUser('dev'),
      labels: const <GitHubLabel>[],
      createdAt: now,
      updatedAt: now,
      closedAt: null,
      htmlUrl: 'https://github.com/ming/store/issues/$index',
      commentsCount: 0,
      isPullRequest: false,
      authorAssociation: 'NONE',
    ),
];

/// 未关闭的 PR，编号 1..[count]。
List<GitHubIssue> fakePulls(DateTime now, {int count = 30}) => <GitHubIssue>[
  for (var index = 1; index <= count; index++)
    GitHubIssue(
      id: 1000 + index,
      number: index,
      title: 'PR $index',
      body: 'Pull body $index',
      state: 'open',
      user: fakeUser('dev'),
      labels: const <GitHubLabel>[],
      createdAt: now,
      updatedAt: now,
      closedAt: null,
      htmlUrl: 'https://github.com/ming/store/pull/$index',
      commentsCount: 0,
      isPullRequest: true,
      authorAssociation: 'NONE',
    ),
];

/// 提交，SHA 为 `sha000`、`sha001`…
List<GitHubCommit> fakeCommits(DateTime now, {int count = 30}) => <GitHubCommit>[
  for (var index = 0; index < count; index++)
    GitHubCommit(
      sha: fakeSha(index),
      message: 'Commit $index',
      author: fakeUser('dev'),
      committer: fakeUser('dev'),
      commitAuthor: GitCommitAuthor(name: 'dev', email: 'd@e.com', date: now),
      commitCommitter: GitCommitAuthor(name: 'dev', email: 'd@e.com', date: now),
      htmlUrl: 'https://github.com/ming/store/commit/${fakeSha(index)}',
    ),
];

/// 三位补零的提交 SHA。
String fakeSha(int index) => 'sha${index.toString().padLeft(3, '0')}';

/// 已完成的 workflow run：偶数成功、奇数失败。
List<WorkflowRun> fakeRuns(DateTime now, {int count = 30}) => <WorkflowRun>[
  for (var index = 0; index < count; index++)
    WorkflowRun(
      id: index + 1,
      name: 'CI $index',
      workflowId: 1,
      status: 'completed',
      conclusion: index.isEven ? 'success' : 'failure',
      headBranch: 'main',
      event: 'push',
      createdAt: now,
      updatedAt: now.add(const Duration(minutes: 3)),
      runStartedAt: now,
      htmlUrl: 'https://github.com/ming/store/actions/runs/${index + 1}',
      displayTitle: 'Run $index',
      actor: fakeUser('dev'),
    ),
];

/// 贡献者，贡献数从 100 递减。
List<GitHubContributor> fakeContributors({int count = 30}) => <GitHubContributor>[
  for (var index = 0; index < count; index++)
    GitHubContributor(user: fakeUser('contributor$index'), contributions: 100 - index),
];

/// Star 用户。
List<GitHubUser> fakeStargazers({int count = 30}) => <GitHubUser>[
  for (var index = 0; index < count; index++) fakeUser('stargazer$index'),
];

/// `sha000` 的提交详情：`lib/main.dart` 3 增 1 删，`logo.png` 新增（无 patch）。
CommitDetail fakeCommitDetail(List<GitHubCommit> commits) => CommitDetail(
  commit: commits.first,
  statsAdditions: 3,
  statsDeletions: 1,
  statsTotal: 4,
  files: const <CommitFile>[
    CommitFile(
      filename: 'lib/main.dart',
      status: 'modified',
      additions: 3,
      deletions: 1,
      changes: 4,
      patch: '@@ -1,2 +1,4 @@\n void main() {\n-  print(0);\n+  print(1);\n+  print(2);\n+  print(3);\n }',
      blobUrl: 'https://github.com/ming/store/blob/main/lib/main.dart',
    ),
    CommitFile(
      filename: 'logo.png',
      status: 'added',
      additions: 0,
      deletions: 0,
      changes: 0,
      patch: '',
      blobUrl: 'https://github.com/ming/store/blob/main/logo.png',
    ),
  ],
);

/// 最新 Release `v2.0.0`，带一个 APK 资产。
ReleaseInfo fakeRelease(DateTime now) => ReleaseInfo(
  tagName: 'v2.0.0',
  name: 'v2.0.0',
  body: 'Release notes',
  htmlUrl: 'https://github.com/ming/store/releases/tag/v2.0.0',
  publishedAt: now,
  prerelease: false,
  draft: false,
  assets: <ReleaseAsset>[
    ReleaseAsset(
      id: 1,
      name: 'app.apk',
      size: 1024,
      downloadUrl: 'https://github.com/ming/store/releases/download/v2.0.0/app.apk',
      contentType: 'application/vnd.android.package-archive',
      createdAt: now,
      downloadCount: 5,
    ),
  ],
);
