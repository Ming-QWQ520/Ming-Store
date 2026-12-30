import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ming_store/core/error/app_exception.dart';
import 'package:ming_store/core/network/github_api.dart';
import 'package:ming_store/core/network/github_api_impl.dart';
import 'package:ming_store/core/network/logging_interceptor.dart';
import '../fake_http_adapter.dart';
import '../github_fixtures.dart';

const _fixedNow = '2026-12-31T12:00:00';

void main() {
  late FakeHttpAdapter adapter;

  GitHubApiImpl create({String token = '', DateTime Function()? now}) {
    final client = Dio(GitHubApiImpl.baseOptions());
    client.httpClientAdapter = adapter;
    return GitHubApiImpl(dio: client, token: token, useGhProxy: true, now: now);
  }

  setUp(() {
    adapter = FakeHttpAdapter.json(const <String, Object?>{});
  });

  group('默认请求配置', () {
    test('基址、请求头与超时', () {
      final options = GitHubApiImpl.baseOptions();
      expect(options.baseUrl, 'https://api.github.com');
      expect(options.connectTimeout, const Duration(seconds: 15));
      expect(options.receiveTimeout, const Duration(seconds: 30));
      expect(options.headers['Accept'], 'application/vnd.github+json');
      expect(options.headers['X-GitHub-Api-Version'], '2022-11-28');
      expect(options.headers['User-Agent'], 'Ming-Store/1.0');
    });

    test('令牌非空时携带 Authorization，为空时不携带', () async {
      adapter = FakeHttpAdapter.json(repoJson(1));
      await create(token: 'fake_token').getRepo('owner', 'repo');
      await create().getRepo('owner', 'repo');
      expect(adapter.requests.first.headers['authorization'], 'Bearer fake_token');
      expect(adapter.requests.last.headers['authorization'], isNull);
      expect(adapter.requests.first.headers['accept'], 'application/vnd.github+json');
      expect(adapter.requests.first.path, '/repos/owner/repo');
    });

    test('请求头日志脱敏鉴权信息', () {
      final described = LoggingInterceptor.describeHeaders(<String, dynamic>{
        'Authorization': 'Bearer secret',
        'x-api-key': 'k',
        'X-Auth-Token': 'custom-secret',
        'Accept': 'application/json',
      });
      expect(described, contains('authorization: ***'));
      expect(described, contains('x-api-key: ***'));
      // 用户为翻译供应商自定义的鉴权头不在任何黑名单里，也必须被脱敏。
      expect(described, contains('x-auth-token: ***'));
      expect(described, contains('accept: application/json'));
      expect(described, isNot(contains('secret')));
      expect(described, isNot(contains('custom-secret')));
    });
  });

  group('搜索与分页', () {
    test('per_page 会被限制在 100 以内，page 最小为 1', () async {
      adapter = FakeHttpAdapter.json(searchResult(reposJson(2)));
      final page = await create().searchRepositories(query: 'flutter', page: 0, perPage: 500);
      final query = adapter.requests.single.queryParameters;
      expect(query['per_page'], 100);
      expect(query['page'], 1);
      expect(page.perPage, 100);
      expect(page.page, 1);
      expect(page.items, hasLength(2));
    });

    test('搜索按 total_count 精确判断 hasMore', () async {
      adapter = FakeHttpAdapter.sequence(<FakeHandler>[
        FakeHttpAdapter.json(searchResult(reposJson(15), totalCount: 25)),
        FakeHttpAdapter.json(searchResult(reposJson(10), totalCount: 25)),
        FakeHttpAdapter.json(searchResult(reposJson(10), totalCount: 10)),
      ]);
      final api = create();
      final first = await api.searchRepositories(query: 'flutter', perPage: 15);
      expect(first.items, hasLength(15));
      expect(first.hasMore, isTrue);
      final second = await api.searchRepositories(query: 'flutter', page: 2, perPage: 15);
      expect(second.hasMore, isFalse);
      final exact = await api.searchRepositories(query: 'flutter', page: 1, perPage: 10);
      expect(exact.items, hasLength(10));
      expect(exact.hasMore, isFalse);
    });

    test('total_count 缺失时按本页条数推断', () async {
      adapter = FakeHttpAdapter.json(<String, Object?>{'items': reposJson(15)});
      final full = await create().searchRepositories(query: 'flutter', perPage: 15);
      expect(full.hasMore, isTrue);
      adapter = FakeHttpAdapter.json(<String, Object?>{'items': reposJson(14)});
      final partial = await create().searchRepositories(query: 'flutter', perPage: 15);
      expect(partial.hasMore, isFalse);
    });

    test('超过 1000 条上限的空页：total_count 再大也没有下一页', () async {
      adapter = FakeHttpAdapter.json(searchResult(const <Object?>[], totalCount: 50000));
      final page = await create().searchRepositories(query: 'flutter', page: 51, perPage: 20);
      expect(page.items, isEmpty);
      expect(page.hasMore, isFalse);
    });

    test('搜索关键词与限定词拼入 q，bestMatch 不传 sort', () async {
      adapter = FakeHttpAdapter.json(searchResult(const <Object?>[]));
      await create().searchRepositories(
        query: ' markdown viewer ',
        language: 'Dart',
        minStars: 100,
        createdAfter: DateTime(2024, 1, 2),
        pushedAfter: DateTime(2024, 3, 4),
        sort: SearchSort.bestMatch,
        order: 'asc',
        page: 3,
        perPage: 20,
      );
      final request = adapter.requests.single;
      expect(request.path, '/search/repositories');
      final query = request.queryParameters;
      expect(query['q'], 'markdown viewer language:Dart stars:>=100 created:>2024-01-02 pushed:>2024-03-04');
      expect(query.containsKey('sort'), isFalse);
      expect(query['order'], 'asc');
      expect(query['page'], 3);
    });

    test('关键词为空时 q 不带前导空格', () async {
      adapter = FakeHttpAdapter.json(searchResult(const <Object?>[]));
      await create().searchRepositories(query: '  ', language: 'Dart');
      expect(adapter.requests.single.queryParameters['q'], 'language:Dart');
    });

    test('搜索排序映射为 stars / forks / updated', () async {
      adapter = FakeHttpAdapter.json(searchResult(const <Object?>[]));
      final api = create();
      await api.searchRepositories(query: 'a', sort: SearchSort.stars);
      await api.searchRepositories(query: 'a', sort: SearchSort.forks);
      await api.searchRepositories(query: 'a', sort: SearchSort.updated);
      expect(
        adapter.requests.map((r) => r.queryParameters['sort']),
        <String>['stars', 'forks', 'updated'],
      );
    });

    test('items 不是数组时抛出 ParseException', () async {
      adapter = FakeHttpAdapter.json(const <String, Object?>{'items': 'bad'});
      final exception = await captureAppException(() => create().searchRepositories(query: 'x'));
      expect(exception, isA<ParseException>());
    });
  });

  group('首页信息流查询串', () {
    final now = DateTime.parse(_fixedNow);

    test('stars：近 30 天有推送且至少 200 Star，按 star 排序', () async {
      adapter = FakeHttpAdapter.json(searchResult(reposJson(3)));
      final page = await create(now: () => now).listFeedRepositories(sort: FeedSort.stars);
      final query = adapter.requests.single.queryParameters;
      expect(query['q'], 'stars:>=200 pushed:>2026-12-01');
      expect(query['sort'], 'stars');
      expect(query['order'], 'desc');
      expect(query['page'], 1);
      expect(query['per_page'], 15);
      expect(page.items.map((r) => r.fullName), <String>[
        'owner/repo0',
        'owner/repo1',
        'owner/repo2',
      ]);
    });

    test('updated：至少 200 Star，按更新时间排序', () async {
      await create(now: () => now).listFeedRepositories(sort: FeedSort.updated);
      final query = adapter.requests.single.queryParameters;
      expect(query['q'], 'stars:>=200');
      expect(query['sort'], 'updated');
    });

    test('created：近 14 天创建且至少 50 Star', () async {
      await create(now: () => now).listFeedRepositories(sort: FeedSort.created);
      final query = adapter.requests.single.queryParameters;
      expect(query['q'], 'created:>2026-12-17 stars:>=50');
      expect(query['sort'], 'created');
    });

    test('可选语言限定、URL 编码与分页参数', () async {
      await create(now: () => now).listFeedRepositories(
        sort: FeedSort.stars,
        language: ' Dart ',
        page: 2,
        perPage: 20,
      );
      final request = adapter.requests.single;
      expect(request.queryParameters['q'], 'stars:>=200 pushed:>2026-12-01 language:Dart');
      expect(request.uri.query, contains('q=stars%3A%3E%3D200+pushed%3A%3E2026-12-01+language%3ADart'));
      expect(request.queryParameters['page'], 2);
      expect(request.queryParameters['per_page'], 20);
    });
  });

  group('错误映射', () {
    test('403 + 速率限制头 → RateLimitException，重置时间正确', () async {
      final resetAt = DateTime.now().add(const Duration(minutes: 10));
      final resetEpoch = resetAt.millisecondsSinceEpoch ~/ 1000;
      adapter = FakeHttpAdapter(
        (_, _) => FakeHttpAdapter.jsonResponse(
          <String, Object?>{'message': 'API rate limit exceeded'},
          statusCode: 403,
          headers: <String, List<String>>{
            'x-ratelimit-remaining': <String>['0'],
            'x-ratelimit-reset': <String>['$resetEpoch'],
          },
        ),
      );
      final exception = await captureAppException(() => create().getRepo('o', 'r'));
      expect(exception, isA<RateLimitException>());
      final rateLimit = exception as RateLimitException;
      expect(rateLimit.statusCode, 403);
      expect(rateLimit.resetAt.millisecondsSinceEpoch, resetEpoch * 1000);
      expect(rateLimit.secondsUntilReset, inInclusiveRange(595, 600));
      expect(rateLimit.serverMessage, 'API rate limit exceeded');
      expect(rateLimit.userMessage, isNotEmpty);
    });

    test('429 无剩余次数头也视为速率限制，retry-after 作为回退', () async {
      adapter = FakeHttpAdapter(
        (_, _) => FakeHttpAdapter.jsonResponse(
          const <String, Object?>{'message': 'You have exceeded a secondary rate limit'},
          statusCode: 429,
          headers: <String, List<String>>{'retry-after': <String>['60']},
        ),
      );
      final before = DateTime.now();
      final exception = await captureAppException(() => create().getRepo('o', 'r'));
      expect(exception, isA<RateLimitException>());
      final rateLimit = exception as RateLimitException;
      expect(rateLimit.statusCode, 429);
      expect(rateLimit.resetAt.isBefore(before.add(const Duration(seconds: 59))), isFalse);
    });

    test('403 无速率限制头 → 普通 ServerException', () async {
      adapter = FakeHttpAdapter.json(
        const <String, Object?>{'message': 'Resource not accessible'},
        statusCode: 403,
      );
      final exception = await captureAppException(() => create().getRepo('o', 'r'));
      expect(exception, isA<ServerException>());
      expect(exception, isNot(isA<RateLimitException>()));
      expect((exception as ServerException).serverMessage, 'Resource not accessible');
    });

    test('403 + retry-after（二级速率限制，无 remaining 头）→ RateLimitException', () async {
      adapter = FakeHttpAdapter(
        (_, _) => FakeHttpAdapter.jsonResponse(
          const <String, Object?>{'message': 'You have exceeded a secondary rate limit'},
          statusCode: 403,
          headers: <String, List<String>>{'retry-after': <String>['30']},
        ),
      );
      final before = DateTime.now();
      final exception = await captureAppException(() => create().getRepo('o', 'r'));
      expect(exception, isA<RateLimitException>());
      final rateLimit = exception as RateLimitException;
      expect(rateLimit.statusCode, 403);
      expect(rateLimit.resetAt.isBefore(before.add(const Duration(seconds: 29))), isFalse);
    });

    test('404 → 仓库不存在或为私有仓库', () async {
      adapter = FakeHttpAdapter.json(
        const <String, Object?>{'message': 'Not Found'},
        statusCode: 404,
      );
      final exception = await captureAppException(() => create().getRepo('o', 'r'));
      expect(exception, isA<ServerException>());
      expect((exception as ServerException).statusCode, 404);
      expect(exception.userMessage, '仓库不存在或为私有仓库');
      expect(exception.serverMessage, 'Not Found');
    });

    test('401 → AuthenticationException', () async {
      adapter = FakeHttpAdapter.json(
        const <String, Object?>{'message': 'Bad credentials'},
        statusCode: 401,
      );
      final exception = await captureAppException(() => create().getRepo('o', 'r'));
      expect(exception, isA<AuthenticationException>());
      expect((exception as AuthenticationException).statusCode, 401);
    });

    test('500 → ServerException 带服务端信息', () async {
      adapter = FakeHttpAdapter.json(
        const <String, Object?>{'message': 'Server Error'},
        statusCode: 500,
      );
      final exception = await captureAppException(() => create().getRepo('o', 'r'));
      expect((exception as ServerException).statusCode, 500);
      expect(exception.serverMessage, 'Server Error');
    });

    test('连接错误 → NetworkException', () async {
      adapter = FakeHttpAdapter(FakeHttpAdapter.connectionError());
      expect(await captureAppException(() => create().getRepo('o', 'r')), isA<NetworkException>());
      adapter = FakeHttpAdapter(FakeHttpAdapter.failure(const SocketException('refused')));
      expect(await captureAppException(() => create().getRepo('o', 'r')), isA<NetworkException>());
    });

    test('超时 → RequestTimeoutException', () async {
      adapter = FakeHttpAdapter(FakeHttpAdapter.receiveTimeout());
      final exception = await captureAppException(() => create().getRepo('o', 'r'));
      expect(exception, isA<RequestTimeoutException>());
    });

    test('响应结构不符 → ParseException', () async {
      adapter = FakeHttpAdapter.json(<Object?>[repoJson(1)]);
      expect(await captureAppException(() => create().getRepo('o', 'r')), isA<ParseException>());
      adapter = FakeHttpAdapter.text('not json', contentType: 'text/html');
      expect(await captureAppException(() => create().getRepo('o', 'r')), isA<ParseException>());
    });
  });
}
