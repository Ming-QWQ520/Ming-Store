import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ming_store/app/router/app_pages.dart';
import 'package:ming_store/app/router/route_paths.dart';
import 'package:ming_store/core/database/app_database.dart';
import 'package:ming_store/core/providers/app_settings.dart';
import 'package:ming_store/core/providers/database_provider.dart';
import 'package:ming_store/core/translation/translation_models.dart';
import 'package:ming_store/core/translation/translation_providers_notifier.dart';
import 'package:ming_store/features/settings/l10n/settings_strings.dart';
import 'package:ming_store/features/settings/presentation/translation_provider_edit_page.dart';
import 'package:ming_store/features/settings/presentation/translation_providers_page.dart';
import 'package:ming_store/shared/l10n/common_strings.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:sqflite_common_ffi/sqflite_common_ffi.dart';

import '../../helpers/test_app.dart';

void main() {
  late AppDatabase database;

  setUpAll(sqfliteFfiInit);

  setUp(() {
    // widget 测试运行在 FakeAsync 中：databaseFactoryFfi 在独立 isolate 里执行 SQL，
    // 其完成依赖真实事件循环，pumpAndSettle 等不到（保存写入会在断言之后才完成）；
    // 无 isolate 的工厂同步执行，结果通过微任务返回，可以被 pump 冲刷出来。
    databaseFactory = databaseFactoryFfiNoIsolate;
    database = AppDatabase.memory();
  });

  tearDown(() async {
    await database.close();
  });

  /// 供应商列表 → 编辑页 两条路由；初始位置决定是新建还是编辑。
  ///
  /// [providers] 不传时使用内置 DeepSeek 条目；`TranslationProviderConfig.deepSeek`
  /// 是工厂构造而非 const，不能直接作为可选参数的默认值。
  Future<GoRouter> pumpEdit(
    WidgetTester tester, {
    String? providerId,
    bool fromList = false,
    List<TranslationProviderConfig>? providers,
  }) async {
    final initialProviders =
        providers ?? <TranslationProviderConfig>[TranslationProviderConfig.deepSeek()];
    usePhoneWindowSize(tester);
    final editLocation = providerId == null
        ? RoutePaths.translationProviderEdit
        : '${RoutePaths.translationProviderEdit}?providerId=$providerId';
    final router = GoRouter(
      initialLocation: fromList ? RoutePaths.translationProviders : editLocation,
      routes: <RouteBase>[
        GoRoute(
          path: RoutePaths.translationProviders,
          pageBuilder: (context, state) =>
              cardPage(state, const TranslationProvidersPage()),
        ),
        GoRoute(
          path: RoutePaths.translationProviderEdit,
          pageBuilder: (context, state) => cardPage(
            state,
            TranslationProviderEditPage(
              providerId: state.uri.queryParameters['providerId'],
            ),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      await buildTestApp(
        child: Router.withConfig(config: router),
        overrides: [
          appDatabaseProvider.overrideWith((ref) => database),
          translationProvidersProvider.overrideWithBuild((ref, _) => initialProviders),
        ],
      ),
    );
    await tester.pumpAndSettle();
    if (fromList) {
      await tester.tap(find.text(SettingsStrings.addProvider));
      await tester.pumpAndSettle();
    }
    return router;
  }

  ProviderContainer containerOf(WidgetTester tester) => ProviderScope.containerOf(
    tester.element(find.byType(TranslationProviderEditPage)),
  );

  Finder field(int index) => find.byType(TextFormField).at(index);

  test('额外请求头解析', () {
    final parsed = parseExtraHeaders('X-A: 1\n\n X-B : two words \nbad line');
    expect(parsed.invalidLine, 4);
    expect(parsed.headers, {'X-A': '1', 'X-B': 'two words'});
    expect(parseExtraHeaders('').invalidLine, isNull);
    expect(parseExtraHeaders('a:b').headers, {'a': 'b'});
  });

  testWidgets('新建：默认 OpenAI-compatible 模板，补全后保存写入列表', (tester) async {
    await pumpEdit(tester);
    expect(find.text(SettingsStrings.newProviderTitle), findsOneWidget);
    expect(tester.widget<TextFormField>(field(0)).controller!.text, 'OpenAI');
    expect(
      tester.widget<TextFormField>(field(1)).controller!.text,
      'https://api.openai.com/v1/chat/completions',
    );
    expect(tester.widget<TextFormField>(field(3)).controller!.text, 'gpt-4o-mini');
    expect(tester.widget<TextFormField>(field(5)).controller!.text, TranslationProviderConfig.defaultResponsePath);

    await tester.enterText(field(0), 'MyProvider');
    await tester.enterText(field(2), 'sk-test');
    await tester.enterText(field(3), 'my-model');
    await tester.enterText(field(4), 'X-Title: hello');
    // 保存后编辑页会跳转到供应商列表，因此先取得容器再触发保存。
    final container = containerOf(tester);
    await tester.tap(find.text(CommonStrings.save));
    await tester.pumpAndSettle();

    final providers = container.read(translationProvidersProvider);
    expect(providers, hasLength(2));
    final saved = providers.last;
    expect(saved.name, 'MyProvider');
    expect(saved.apiKey, 'sk-test');
    expect(saved.model, 'my-model');
    expect(saved.extraHeaders, {'X-Title': 'hello'});
    expect(saved.isConfigured, isTrue);
    expect(saved.id, isNot(AppSettings.deepSeekProviderId));
    // 保存后返回上一页。
    expect(find.byType(TranslationProviderEditPage), findsNothing);
    expect(find.byType(TranslationProvidersPage), findsOneWidget);
    expect(find.text('MyProvider'), findsOneWidget);
  });

  testWidgets('校验：名称与模型必填，Base URL 必须是 http(s)', (tester) async {
    await pumpEdit(tester);
    await tester.enterText(field(0), '');
    await tester.enterText(field(1), 'ftp://x');
    await tester.enterText(field(3), '');
    await tester.tap(find.text(CommonStrings.save));
    await tester.pumpAndSettle();
    expect(find.text(SettingsStrings.nameRequired), findsOneWidget);
    expect(find.text(SettingsStrings.baseUrlInvalid), findsOneWidget);
    expect(find.text(SettingsStrings.modelRequired), findsOneWidget);
    expect(containerOf(tester).read(translationProvidersProvider), hasLength(1));
  });

  testWidgets('内置 DeepSeek：名称与地址锁定，可改 Key 与模型，ID 不变', (tester) async {
    await pumpEdit(tester, providerId: AppSettings.deepSeekProviderId);
    expect(find.text(SettingsStrings.editProviderTitle), findsOneWidget);
    expect(find.text(SettingsStrings.builtInProviderHint), findsOneWidget);
    expect(tester.widget<TextFormField>(field(0)).enabled, isFalse);
    expect(tester.widget<TextFormField>(field(1)).enabled, isFalse);
    expect(tester.widget<TextFormField>(field(4)).enabled, isFalse);
    expect(tester.widget<TextFormField>(field(3)).enabled, isNot(isFalse));

    await tester.enterText(field(2), 'sk-deepseek');
    await tester.enterText(field(3), 'deepseek-reasoner');
    // 保存后编辑页会跳转到供应商列表，因此先取得容器再触发保存。
    final container = containerOf(tester);
    await tester.tap(find.text(CommonStrings.save));
    await tester.pumpAndSettle();

    final providers = container.read(translationProvidersProvider);
    expect(providers, hasLength(1));
    expect(providers.single.id, AppSettings.deepSeekProviderId);
    expect(providers.single.apiKey, 'sk-deepseek');
    expect(providers.single.model, 'deepseek-reasoner');
    expect(providers.single.baseUrl, TranslationProviderConfig.deepSeek().baseUrl);
  });

  testWidgets('从列表进入新建页', (tester) async {
    await pumpEdit(tester, fromList: true);
    expect(find.byType(TranslationProviderEditPage), findsOneWidget);
    expect(find.text(SettingsStrings.newProviderTitle), findsOneWidget);
  });
}
