import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ming_store/core/network/github_api.dart';
import 'package:ming_store/core/network/github_api_impl.dart';
import '../fake_http_adapter.dart';
import '../github_fixtures.dart';

void main() {
  late FakeHttpAdapter adapter;

  /// 创建被测对象；必须在测试给 [adapter] 赋值**之后**调用。
  ///
  /// Dio 只持有创建时传入的适配器实例，之后再给 `adapter` 变量重新赋值
  /// 不会影响已经创建好的 Dio，因此不能在 `setUp` 里一次性创建。
  GitHubApiImpl create() {
    final client = Dio(GitHubApiImpl.baseOptions());
    client.httpClientAdapter = adapter;
    return GitHubApiImpl(dio: client, useGhProxy: true);
  }

  setUp(() {
    adapter = FakeHttpAdapter.json(const <String, Object?>{});
  });

  group('仓库', () {
    test('getRepo 解析仓库', () async {
      adapter = FakeHttpAdapter.json(repoJson(3));
      final api = create();
      final repo = await api.getRepo('owner', 'repo');
      expect(repo.fullName, 'owner/repo3');
      expect(repo.stargazersCount, 30);
      expect(repo.ownerLogin, 'owner');
    });
  });

  group('Issue / PR', () {
    test('listIssues 过滤掉 PR，并携带状态 / 标签 / 分页参数', () async {
      adapter = FakeHttpAdapter.json(<Object?>[
        <String, Object?>{'number': 1},
        <String, Object?>{'number': 2, 'pull_request': <String, Object?>{}},
      ]);
      final api = create();
      final issues = await api.listIssues(
        owner: 'o',
        repo: 'r',
        state: IssueStateFilter.closed,
        labels: 'bug,ui',
        sort: IssueSort.comments,
        page: 2,
        perPage: 10,
      );
      expect(issues.items.map((i) => i.number), <int>[1]);
      // 原始返回 2 条（含 1 个 PR），按原始条数判断是否还有下一页。
      expect(issues.hasMore, isFalse);
      final query = adapter.requests.single.queryParameters;
      expect(query['state'], 'closed');
      expect(query['labels'], 'bug,ui');
      expect(query['sort'], 'comments');
      expect(query['direction'], 'desc');
      expect(query['page'], 2);
      expect(query['per_page'], 10);
    });

    test('listPulls / getPull 标记为 PR', () async {
      adapter = FakeHttpAdapter.sequence(<FakeHandler>[
        FakeHttpAdapter.json(<Object?>[
          <String, Object?>{'number': 1, 'title': 'PR'},
        ]).call,
        FakeHttpAdapter.json(
          <String, Object?>{'number': 2, 'title': 'PR2'},
        ).call,
      ]);
      final api = create();
      final pulls = await api.listPulls(owner: 'o', repo: 'r', sort: IssueSort.updated);
      expect(pulls.single.isPullRequest, isTrue);
      expect(adapter.requests.single.queryParameters['state'], 'open');
      expect(adapter.requests.single.queryParameters['sort'], 'updated');
      expect((await api.getPull('o', 'r', 2)).isPullRequest, isTrue);
    });

    test('listPulls 的「最多评论」映射为 popularity（/pulls 不支持 sort=comments）', () async {
      adapter = FakeHttpAdapter.json(<Object?>[]);
      await create().listPulls(owner: 'o', repo: 'r', sort: IssueSort.comments);
      expect(adapter.requests.single.queryParameters['sort'], 'popularity');
      // Issue 接口本身支持 comments。
      await create().listIssues(owner: 'o', repo: 'r', sort: IssueSort.comments);
      expect(adapter.requests.last.queryParameters['sort'], 'comments');
    });

    test('Issue 详情、评论与 PR 文件', () async {
      adapter = FakeHttpAdapter.sequence(<FakeHandler>[
        FakeHttpAdapter.json(
          <String, Object?>{'number': 7, 'title': 'Crash'},
        ).call,
        FakeHttpAdapter.json(<Object?>[
          <String, Object?>{'id': 1, 'body': '+1'},
        ]).call,
        FakeHttpAdapter.json(<Object?>[
          <String, Object?>{'filename': 'a.dart', 'status': 'modified'},
        ]).call,
      ]);
      final api = create();
      expect((await api.getIssue('o', 'r', 7)).title, 'Crash');
      expect(adapter.requests.first.path, '/repos/o/r/issues/7');
      final comments = await api.listIssueComments(owner: 'o', repo: 'r', number: 7, perPage: 5);
      expect(comments.single.body, '+1');
      expect(adapter.requests.last.queryParameters['per_page'], 5);
      final files = await api.listPullFiles(owner: 'o', repo: 'r', number: 7);
      expect(files.single.filename, 'a.dart');
      expect(adapter.requests.last.path, '/repos/o/r/pulls/7/files');
    });
  });

  group('Actions / 贡献者 / 分支 / Star', () {
    test('workflow runs / jobs / contributors / branches / stargazers 解析', () async {
      adapter = FakeHttpAdapter.sequence(<FakeHandler>[
        FakeHttpAdapter.json(<String, Object?>{
          'workflow_runs': <Object?>[
            <String, Object?>{'id': 1, 'status': 'completed', 'conclusion': 'success'},
          ],
        }).call,
        FakeHttpAdapter.json(<String, Object?>{
          'jobs': <Object?>[
            <String, Object?>{'id': 2, 'name': 'build'},
          ],
        }).call,
        FakeHttpAdapter.json(<Object?>[
          <String, Object?>{'login': 'a', 'contributions': 5},
        ]).call,
        FakeHttpAdapter.json(<Object?>[
          <String, Object?>{'name': 'main', 'commit': <String, Object?>{'sha': 's'}},
        ]).call,
        FakeHttpAdapter.json(<Object?>[
          <String, Object?>{'login': 'fan'},
        ]).call,
      ]);
      final api = create();
      final runs = await api.listWorkflowRuns(owner: 'o', repo: 'r', branch: 'dev');
      expect(runs.single.isSuccess, isTrue);
      expect(adapter.requests.first.queryParameters['branch'], 'dev');
      final jobs = await api.listWorkflowJobs('o', 'r', 1);
      expect(jobs.single.name, 'build');
      expect(adapter.requests.last.queryParameters['per_page'], 100);
      final contributors = await api.listContributors(owner: 'o', repo: 'r');
      expect(contributors.single.contributions, 5);
      final branches = await api.listBranches(owner: 'o', repo: 'r');
      expect(branches.single.name, 'main');
      final stargazers = await api.listStargazers(owner: 'o', repo: 'r');
      expect(stargazers.single.login, 'fan');
    });

    test('空仓库 contributors 返回 204 时得到空列表', () async {
      adapter = FakeHttpAdapter(FakeHttpAdapter.text('', statusCode: 204).call);
      final api = create();
      expect(await api.listContributors(owner: 'o', repo: 'r'), isEmpty);
    });
  });

  group('提交', () {
    test('listCommits 携带 sha 与分页，getCommit 解析详情', () async {
      adapter = FakeHttpAdapter.sequence(<FakeHandler>[
        FakeHttpAdapter.json(<Object?>[
          <String, Object?>{'sha': 'abc', 'commit': <String, Object?>{'message': 'M'}},
        ]).call,
        FakeHttpAdapter.json(<String, Object?>{
          'sha': 'abc',
          'commit': <String, Object?>{'message': 'M'},
          'stats': <String, Object?>{'additions': 3, 'deletions': 1, 'total': 4},
          'files': <Object?>[],
        }).call,
      ]);
      final api = create();
      final commits = await api.listCommits(owner: 'o', repo: 'r', sha: 'dev', perPage: 5);
      expect(commits.single.title, 'M');
      final query = adapter.requests.first.queryParameters;
      expect(query['sha'], 'dev');
      expect(query['per_page'], 5);
      final detail = await api.getCommit('o', 'r', 'abc');
      expect(detail.statsTotal, 4);
      expect(adapter.requests.last.path, '/repos/o/r/commits/abc');
    });
  });

  group('Release', () {
    test('getLatestRelease 404 返回 null，成功时解析', () async {
      adapter = FakeHttpAdapter.sequence(<FakeHandler>[
        FakeHttpAdapter.json(
          const <String, Object?>{'message': 'Not Found'},
          statusCode: 404,
        ).call,
        FakeHttpAdapter.json(<String, Object?>{
          'tag_name': 'v2',
          'assets': <Object?>[
            <String, Object?>{'name': 'app.apk'},
          ],
        }).call,
      ]);
      final api = create();
      expect(await api.getLatestRelease('o', 'r'), isNull);
      final release = await api.getLatestRelease('o', 'r');
      expect(release?.tagName, 'v2');
      expect(release?.assets.single.isApk, isTrue);
    });

    test('listReleases 解析列表', () async {
      adapter = FakeHttpAdapter.json(<Object?>[
        <String, Object?>{'tag_name': 'v1'},
        <String, Object?>{'tag_name': 'v2'},
      ]);
      final api = create();
      final releases = await api.listReleases(owner: 'o', repo: 'r');
      expect(releases.map((r) => r.tagName), <String>['v1', 'v2']);
    });
  });
}
