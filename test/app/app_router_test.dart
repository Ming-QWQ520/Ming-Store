import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ming_store/app/router/app_router.dart';
import 'package:ming_store/app/router/route_paths.dart';
import 'package:ming_store/app/widgets/route_error_page.dart';
import 'package:ming_store/shared/l10n/common_strings.dart';

import '../helpers/test_app.dart';

void main() {
  late ProviderContainer container;
  late GoRouter router;

  setUp(() {
    container = ProviderContainer();
    router = container.read(routerProvider);
  });

  tearDown(() => container.dispose());

  RouteMatchList match(String location) =>
      router.configuration.findMatch(Uri.parse(location));

  test('五个底部导航分支均可匹配且不带参数', () {
    for (final path in <String>[
      RoutePaths.feed,
      RoutePaths.search,
      RoutePaths.downloads,
      RoutePaths.library,
      RoutePaths.settings,
    ]) {
      final result = match(path);
      expect(result.isError, isFalse, reason: path);
      expect(result.uri.path, path);
      expect(result.pathParameters, isEmpty);
    }
  });

  test('仓库详情及其全部子路由可匹配并解析路径参数', () {
    final cases = <String, Map<String, String>>{
      RoutePaths.repo('flutter', 'flutter'): {'owner': 'flutter', 'repo': 'flutter'},
      RoutePaths.issues('o', 'r'): {'owner': 'o', 'repo': 'r'},
      RoutePaths.issueDetail('o', 'r', 12): {'owner': 'o', 'repo': 'r', 'number': '12'},
      RoutePaths.pulls('o', 'r'): {'owner': 'o', 'repo': 'r'},
      RoutePaths.pullDetail('o', 'r', 3): {'owner': 'o', 'repo': 'r', 'number': '3'},
      RoutePaths.actions('o', 'r'): {'owner': 'o', 'repo': 'r'},
      RoutePaths.actionRunDetail('o', 'r', 99): {'owner': 'o', 'repo': 'r', 'runId': '99'},
      RoutePaths.contributors('o', 'r'): {'owner': 'o', 'repo': 'r'},
      RoutePaths.stargazers('o', 'r'): {'owner': 'o', 'repo': 'r'},
      RoutePaths.commits('o', 'r'): {'owner': 'o', 'repo': 'r'},
      RoutePaths.commitDetail('o', 'r', 'abc123'): {'owner': 'o', 'repo': 'r', 'sha': 'abc123'},
      RoutePaths.tree('o', 'r'): {'owner': 'o', 'repo': 'r'},
      RoutePaths.tree('o', 'r', path: 'packages/core'): {
        'owner': 'o',
        'repo': 'r',
        'path': 'packages/core',
      },
      RoutePaths.blob('o', 'r', path: 'lib/main.dart'): {
        'owner': 'o',
        'repo': 'r',
        'path': 'lib/main.dart',
      },
    };
    for (final entry in cases.entries) {
      final result = match(entry.key);
      expect(result.isError, isFalse, reason: entry.key);
      expect(result.uri.path, entry.key);
      expect(result.pathParameters, entry.value);
    }
  });

  test('tree / blob / commits 保留 ref 查询参数', () {
    for (final location in <String>[
      RoutePaths.tree('o', 'r', path: 'lib', ref: 'dev'),
      RoutePaths.blob('o', 'r', path: 'lib/a.dart', ref: 'dev'),
      '/repo/o/r/commits?ref=dev',
    ]) {
      final result = match(location);
      expect(result.isError, isFalse, reason: location);
      expect(result.uri.queryParameters['ref'], 'dev');
    }
  });

  test('设置子路由：供应商列表与编辑页（providerId 查询参数）', () {
    expect(match(RoutePaths.translationProviders).isError, isFalse);
    final edit = match('${RoutePaths.translationProviderEdit}?providerId=deepseek');
    expect(edit.isError, isFalse);
    expect(edit.uri.queryParameters['providerId'], 'deepseek');
    expect(match(RoutePaths.translationProviderEdit).isError, isFalse);
  });

  test('未知路径无法匹配，交给 errorBuilder', () {
    for (final location in <String>['/no/such/page', '/repo/o/r/unknown', '/settings/x']) {
      expect(match(location).isError, isTrue, reason: location);
    }
  });

  test('路由名称唯一且与契约 RouteNames 一致', () {
    final names = RouteBase.routesRecursively(router.configuration.routes)
        .whereType<GoRoute>()
        .map((route) => route.name)
        .nonNulls
        .toList();
    expect(names.toSet().length, names.length);
    for (final name in <String>[
      RouteNames.feed,
      RouteNames.search,
      RouteNames.downloads,
      RouteNames.library,
      RouteNames.settings,
      RouteNames.repo,
      RouteNames.issueList,
      RouteNames.issueDetail,
      RouteNames.pullList,
      RouteNames.pullDetail,
      RouteNames.actions,
      RouteNames.actionRunDetail,
      RouteNames.contributors,
      RouteNames.stargazers,
      RouteNames.commits,
      RouteNames.commitDetail,
      RouteNames.tree,
      RouteNames.blob,
      RouteNames.translationProviders,
      RouteNames.translationProviderEdit,
    ]) {
      expect(names, contains(name));
    }
    expect(names, hasLength(20));
  });

  testWidgets('redirect：根路径回首页，非法整数参数回列表页，合法路径放行', (tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    final context = tester.element(find.byType(SizedBox));
    final parser = router.routeInformationParser;

    Future<RouteMatchList> parse(String path) => parser.parseRouteInformationWithDependencies(
      RouteInformation(uri: Uri.parse(path)),
      context,
    );

    expect((await parse('/')).uri.path, RoutePaths.feed);
    expect((await parse('/repo/o/r/issues/abc')).uri.path, RoutePaths.issues('o', 'r'));
    // 拉取请求详情的非法编号应退回拉取请求列表，而不是议题列表。
    expect((await parse('/repo/o/r/pulls/abc')).uri.path, RoutePaths.pulls('o', 'r'));
    expect((await parse('/repo/o/r/actions/x')).uri.path, RoutePaths.actions('o', 'r'));
    final ok = await parse(RoutePaths.issueDetail('o', 'r', 7));
    expect(ok.uri.path, RoutePaths.issueDetail('o', 'r', 7));
    expect(ok.pathParameters['number'], '7');
  });

  testWidgets('错误路径显示友好错误页，返回首页按钮可跳转', (tester) async {
    usePhoneWindowSize(tester);
    final testRouter = GoRouter(
      initialLocation: '/no/such/page',
      redirect: redirectAppRoute,
      errorBuilder: buildRouteErrorPage,
      routes: <RouteBase>[
        GoRoute(
          path: RoutePaths.feed,
          builder: (_, _) => const Text('feed-home'),
        ),
      ],
    );
    addTearDown(testRouter.dispose);
    await tester.pumpWidget(
      await buildTestApp(child: Router.withConfig(config: testRouter)),
    );
    await tester.pumpAndSettle();

    expect(find.byType(RouteErrorPage), findsOneWidget);
    expect(find.text(CommonStrings.pageNotFound), findsOneWidget);
    expect(find.text(CommonStrings.backToHome), findsOneWidget);

    await tester.tap(find.text(CommonStrings.backToHome));
    await tester.pumpAndSettle();
    expect(find.text('feed-home'), findsOneWidget);
    expect(find.byType(RouteErrorPage), findsNothing);
  });
}
