import 'package:flutter_test/flutter_test.dart';
import 'package:ming_store/core/network/github_models.dart';

Map<String, Object?> _userJson() => <String, Object?>{
  'id': 1,
  'login': 'octocat',
  'avatar_url': 'https://avatars.githubusercontent.com/u/1',
  'html_url': 'https://github.com/octocat',
  'type': 'User',
};

Map<String, Object?> _repoJson() => <String, Object?>{
  'id': 1296269,
  'name': 'hello',
  'full_name': 'octocat/hello',
  'owner': _userJson(),
  'description': 'demo',
  'html_url': 'https://github.com/octocat/hello',
  'language': 'Dart',
  'stargazers_count': 80,
  'watchers_count': 80,
  'forks_count': 9,
  'open_issues_count': 0,
  'topics': <String>['dart', 'demo'],
  'default_branch': 'main',
  'license': <String, Object?>{'key': 'mit', 'name': 'MIT', 'spdx_id': 'MIT'},
  'created_at': '2024-01-01T00:00:00Z',
  'updated_at': '2024-01-02T00:00:00Z',
  'pushed_at': '2024-01-03T00:00:00Z',
  'archived': false,
  'fork': true,
  'has_issues': true,
};

void main() {
  group('GitHubUser', () {
    test('完整字段解析', () {
      final user = GitHubUser.fromJson(_userJson());
      expect(user.login, 'octocat');
      expect(user.id, 1);
      expect(user.isOrganization, isFalse);
    });

    test('组织类型与字段缺失容错', () {
      expect(GitHubUser.fromJson({'type': 'Organization'}).isOrganization, isTrue);
      final empty = GitHubUser.fromJson(const <String, Object?>{});
      expect(empty.login, '');
      expect(empty.type, 'User');
      expect(empty.id, 0);
    });
  });

  group('GitHubLicense', () {
    test('优先展示 SPDX 标识', () {
      final license = GitHubLicense.fromJson({
        'key': 'gpl-3.0',
        'name': 'GNU General Public License v3.0',
        'spdx_id': 'GPL-3.0',
      });
      expect(license.displayName, 'GPL-3.0');
      expect(license.isEmpty, isFalse);
    });

    test('无 SPDX 时退回名称，全部缺失为空', () {
      expect(GitHubLicense.fromJson({'name': 'Custom'}).displayName, 'Custom');
      expect(GitHubLicense.fromJson(const <String, Object?>{}).isEmpty, isTrue);
    });
  });

  group('GitHubRepo', () {
    test('完整字段解析', () {
      final repo = GitHubRepo.fromJson(_repoJson());
      expect(repo.fullName, 'octocat/hello');
      expect(repo.description, 'demo');
      expect(repo.ownerLogin, 'octocat');
      expect(repo.stargazersCount, 80);
      expect(repo.watchersCount, 80);
      expect(repo.openIssuesCount, 0);
      expect(repo.topics, <String>['dart', 'demo']);
      expect(repo.license.displayName, 'MIT');
      expect(repo.createdAt?.year, 2024);
      expect(repo.isFork, isTrue);
      expect(repo.hasIssues, isTrue);
      expect(repo.avatarUrl, contains('avatars.githubusercontent.com'));
    });

    test('字段缺失时使用安全默认值', () {
      final repo = GitHubRepo.fromJson(const <String, Object?>{'id': '42'});
      expect(repo.id, 42);
      expect(repo.defaultBranch, 'main');
      expect(repo.topics, isEmpty);
      expect(repo.license.isEmpty, isTrue);
      expect(repo.owner.login, '');
      expect(repo.createdAt, isNull);
      expect(repo.hasIssues, isTrue);
      expect(repo.description, isEmpty);
    });
  });

  group('GitHubLabel', () {
    test('解析颜色与描述', () {
      final label = GitHubLabel.fromJson({
        'name': 'bug',
        'color': 'd73a4a',
        'description': "Isn't working",
      });
      expect(label.name, 'bug');
      expect(label.color, 'd73a4a');
      expect(label.description, "Isn't working");
      expect(GitHubLabel.fromJson(const <String, Object?>{}).name, isEmpty);
    });
  });

  group('GitHubIssue', () {
    test('Issue 解析（非 PR）', () {
      final issue = GitHubIssue.fromJson(<String, Object?>{
        'id': 1,
        'number': 7,
        'title': 'Crash',
        'body': 'steps',
        'state': 'open',
        'user': _userJson(),
        'labels': <Object?>[
          <String, Object?>{'name': 'bug', 'color': 'fff'},
        ],
        'created_at': '2024-01-01T00:00:00Z',
        'comments': 3,
        'author_association': 'NONE',
      });
      expect(issue.number, 7);
      expect(issue.isOpen, isTrue);
      expect(issue.isPullRequest, isFalse);
      expect(issue.labels.single.name, 'bug');
      expect(issue.commentsCount, 3);
      expect(issue.closedAt, isNull);
    });

    test('PR 通过 pull_request 字段识别；缺失字段容错', () {
      final pull = GitHubIssue.fromJson(<String, Object?>{
        'number': '12',
        'pull_request': <String, Object?>{'url': 'x'},
      });
      expect(pull.number, 12);
      expect(pull.isPullRequest, isTrue);
      expect(pull.state, 'open');
      expect(pull.user.login, '');
      expect(pull.labels, isEmpty);
    });
  });

  group('GitHubComment', () {
    test('解析评论与作者', () {
      final comment = GitHubComment.fromJson(<String, Object?>{
        'id': 5,
        'user': _userJson(),
        'body': '+1',
        'created_at': '2024-02-02T00:00:00Z',
        'author_association': 'MEMBER',
      });
      expect(comment.id, 5);
      expect(comment.user.login, 'octocat');
      expect(comment.body, '+1');
      expect(comment.createdAt?.month, 2);
      expect(GitHubComment.fromJson(const <String, Object?>{}).user.login, isEmpty);
    });
  });

  group('PullRequestFile', () {
    test('解析变更统计', () {
      final file = PullRequestFile.fromJson(<String, Object?>{
        'filename': 'lib/a.dart',
        'status': 'modified',
        'additions': 10,
        'deletions': 2,
        'changes': 12,
        'blob_url': 'https://github.com/o/r/blob/x/lib/a.dart',
      });
      expect(file.filename, 'lib/a.dart');
      expect(file.changes, 12);
      expect(file.blobUrl, contains('/blob/'));
      expect(PullRequestFile.fromJson(const <String, Object?>{}).status, isEmpty);
    });
  });

  group('WorkflowRun', () {
    test('解析成功运行与时长', () {
      final run = WorkflowRun.fromJson(<String, Object?>{
        'id': 9,
        'name': 'CI',
        'workflow_id': 3,
        'status': 'completed',
        'conclusion': 'success',
        'head_branch': 'main',
        'event': 'push',
        'created_at': '2024-03-01T00:00:00Z',
        'updated_at': '2024-03-01T00:03:30Z',
        'run_started_at': '2024-03-01T00:00:10Z',
        'html_url': 'https://github.com/o/r/actions/runs/9',
        'display_title': 'Merge #1',
        'actor': _userJson(),
      });
      expect(run.isSuccess, isTrue);
      expect(run.isFailure, isFalse);
      expect(run.isRunning, isFalse);
      expect(run.duration, const Duration(minutes: 3, seconds: 20));
      expect(run.actor.login, 'octocat');
    });

    test('进行中与失败运行', () {
      final running = WorkflowRun.fromJson(const <String, Object?>{
        'status': 'in_progress',
      });
      expect(running.isRunning, isTrue);
      expect(running.duration, isNull);
      final failed = WorkflowRun.fromJson(const <String, Object?>{
        'status': 'completed',
        'conclusion': 'timed_out',
      });
      expect(failed.isFailure, isTrue);
      expect(failed.isSuccess, isFalse);
    });
  });

  group('WorkflowJob', () {
    test('解析 Job', () {
      final job = WorkflowJob.fromJson(<String, Object?>{
        'id': 11,
        'name': 'build',
        'status': 'completed',
        'conclusion': 'failure',
        'run_id': 9,
      });
      expect(job.name, 'build');
      expect(job.conclusion, 'failure');
      expect(job.runId, 9);
      expect(WorkflowJob.fromJson(const <String, Object?>{}).startedAt, isNull);
    });
  });

  group('GitCommitAuthor', () {
    test('解析姓名、邮箱与日期', () {
      final author = GitCommitAuthor.fromJson(<String, Object?>{
        'name': 'Octo Cat',
        'email': 'octo@example.com',
        'date': '2024-04-01T00:00:00Z',
      });
      expect(author.name, 'Octo Cat');
      expect(author.email, 'octo@example.com');
      expect(author.date?.day, 1);
      expect(GitCommitAuthor.empty().name, isEmpty);
    });
  });

  group('GitHubCommit', () {
    test('解析提交信息、作者与短 SHA', () {
      final commit = GitHubCommit.fromJson(<String, Object?>{
        'sha': '0d1c2b3a4f5e6d7c8b9a0f1e2d3c4b5a6f7e8d9c',
        'commit': <String, Object?>{
          'message': 'Fix bug\n\nLong description',
          'author': <String, Object?>{
            'name': 'A',
            'email': 'a@x.com',
            'date': '2024-04-01T00:00:00Z',
          },
          'committer': <String, Object?>{
            'name': 'C',
            'email': 'c@x.com',
            'date': '2024-04-02T00:00:00Z',
          },
        },
        'author': _userJson(),
      });
      expect(commit.shortSha, '0d1c2b3');
      expect(commit.title, 'Fix bug');
      expect(commit.author.login, 'octocat');
      expect(commit.committer.login, '');
      expect(commit.date?.day, 2);
    });
  });

  group('CommitDetail', () {
    test('解析统计与文件列表', () {
      final detail = CommitDetail.fromJson(<String, Object?>{
        'sha': 'abc',
        'commit': const <String, Object?>{'message': 'M'},
        'stats': <String, Object?>{'additions': 3, 'deletions': 1, 'total': 4},
        'files': <Object?>[
          <String, Object?>{
            'filename': 'a.dart',
            'patch': '@@ -1 +1 @@',
            'additions': 3,
            'deletions': 1,
            'changes': 4,
          },
        ],
      });
      expect(detail.statsTotal, 4);
      expect(detail.files.single.patch, '@@ -1 +1 @@');
      expect(detail.commit.title, 'M');
      expect(
        CommitDetail.fromJson(const <String, Object?>{}).files,
        isEmpty,
      );
    });
  });

  group('RepoContent', () {
    test('文件条目：扩展名与类型判断', () {
      final file = RepoContent.fromJson(const <String, Object?>{
        'name': 'main.dart',
        'path': 'lib/main.dart',
        'type': 'file',
        'size': 10,
        'content': 'aGk=',
        'encoding': 'base64',
      });
      expect(file.isFile, isTrue);
      expect(file.isDir, isFalse);
      expect(file.extension, 'dart');
      expect(file.content, 'aGk=');
    });

    test('目录条目与无扩展名文件', () {
      final dir = RepoContent.fromJson(const <String, Object?>{
        'name': 'lib',
        'path': 'lib',
        'type': 'dir',
      });
      expect(dir.isDir, isTrue);
      expect(dir.extension, isEmpty);
      expect(RepoContent.fromJson(const <String, Object?>{'name': 'Makefile'}).extension, isEmpty);
      expect(RepoContent.fromJson(const <String, Object?>{'name': '.gitignore'}).extension, isEmpty);
    });
  });

  group('BranchInfo', () {
    test('解析分支名与提交 SHA', () {
      final branch = BranchInfo.fromJson(const <String, Object?>{
        'name': 'main',
        'commit': <String, Object?>{'sha': 'abc123'},
        'protected': true,
      });
      expect(branch.name, 'main');
      expect(branch.sha, 'abc123');
      expect(branch.protected, isTrue);
      expect(BranchInfo.fromJson(const <String, Object?>{}).sha, isEmpty);
    });
  });

  group('ReleaseAsset', () {
    test('解析资产与 APK 判断', () {
      final apk = ReleaseAsset.fromJson(const <String, Object?>{
        'id': 1,
        'name': 'app-arm64.apk',
        'size': 1024,
        'browser_download_url': 'https://github.com/o/r/releases/download/v1/app.apk',
        'content_type': 'application/vnd.android.package-archive',
        'download_count': 5,
      });
      expect(apk.isApk, isTrue);
      expect(apk.size, 1024);
      expect(apk.downloadCount, 5);
      expect(ReleaseAsset.fromJson(const <String, Object?>{'name': 'a.txt'}).isApk, isFalse);
    });
  });

  group('ReleaseInfo', () {
    test('解析 Release 与资产', () {
      final release = ReleaseInfo.fromJson(<String, Object?>{
        'tag_name': 'v1.0.0',
        'name': 'First',
        'body': 'notes',
        'html_url': 'https://github.com/o/r/releases/tag/v1.0.0',
        'published_at': '2024-05-01T00:00:00Z',
        'assets': <Object?>[
          <String, Object?>{'name': 'app.apk', 'size': 1},
        ],
      });
      expect(release.tagName, 'v1.0.0');
      expect(release.assets.single.isApk, isTrue);
      expect(release.isApkRelease, isTrue);
      expect(release.prerelease, isFalse);
    });
  });

  group('GitHubContributor', () {
    test('解析贡献者与贡献次数', () {
      final contributor = GitHubContributor.fromJson(<String, Object?>{
        ..._userJson(),
        'contributions': 42,
      });
      expect(contributor.user.login, 'octocat');
      expect(contributor.contributions, 42);
    });
  });
}
