import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ming_store/app/router/app_pages.dart';
import 'package:ming_store/app/router/route_paths.dart';
import 'package:ming_store/core/database/app_database.dart';
import 'package:ming_store/core/providers/app_settings.dart';
import 'package:ming_store/core/providers/database_provider.dart';
import 'package:ming_store/core/providers/settings_provider.dart';
import 'package:ming_store/core/translation/translation_models.dart';
import 'package:ming_store/core/translation/translation_providers_notifier.dart';
import 'package:ming_store/features/settings/l10n/settings_strings.dart';
import 'package:ming_store/features/settings/presentation/translation_provider_edit_page.dart';
import 'package:ming_store/features/settings/presentation/translation_providers_page.dart';
import 'package:ming_store/shared/l10n/common_strings.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:sqflite_common_ffi/sqflite_common_ffi.dart';

import '../../helpers/test_app.dart';

const _custom = TranslationProviderConfig(
  id: 'custom',
  name: 'Custom',
  baseUrl: 'https://api.example.com/v1/chat/completions',
  apiKey: 'sk-1',
  model: 'gpt-x',
);

/// 只包含翻译供应商两个页面的路由，初始位于供应商列表。
GoRouter _providersRouter({String initialLocation = RoutePaths.translationProviders}) =>
    GoRouter(
      initialLocation: initialLocation,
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

void main() {
  late AppDatabase database;

  setUpAll(sqfliteFfiInit);

  setUp(() {
    // widget 测试运行在 FakeAsync 中：databaseFactoryFfi 在独立 isolate 里执行 SQL，
    // 其完成依赖真实事件循环，pumpAndSettle 等不到；无 isolate 的工厂同步执行，
    // 结果通过微任务返回，可以被 pump 冲刷出来。
    databaseFactory = databaseFactoryFfiNoIsolate;
    database = AppDatabase.memory();
  });

  tearDown(() async {
    await database.close();
  });

  Future<void> pumpProviders(
    WidgetTester tester, {
    required List<TranslationProviderConfig> providers,
    String activeId = 'deepseek',
    String initialLocation = RoutePaths.translationProviders,
    GoRouter Function()? routerFactory,
  }) async {
    usePhoneWindowSize(tester);
    final router = (routerFactory ?? () => _providersRouter(initialLocation: initialLocation))();
    addTearDown(router.dispose);
    await tester.pumpWidget(
      await buildTestApp(
        settings: AppSettings.defaults().copyWith(activeTranslationProviderId: activeId),
        child: Router.withConfig(config: router),
        overrides: [
          appDatabaseProvider.overrideWith((ref) => database),
          translationProvidersProvider.overrideWithBuild((ref, _) => providers),
        ],
      ),
    );
    await tester.pumpAndSettle();
  }

  ProviderContainer containerOf(WidgetTester tester, Type page) =>
      ProviderScope.containerOf(tester.element(find.byType(page)));

  Finder iconButton(String tooltip) => find.byWidgetPredicate(
    (widget) => widget is IconButton && widget.tooltip == tooltip,
    description: 'IconButton($tooltip)',
  );

  /// 指定供应商那一行里的图标按钮：列表有多条时，每行都带同样的删除按钮。
  Finder rowIconButton(String providerName, String tooltip) => find.descendant(
    of: find.widgetWithText(DecorationListItem, providerName),
    matching: iconButton(tooltip),
  );

  testWidgets('列表显示名称、模型、配置状态与当前供应商', (tester) async {
    await pumpProviders(tester, providers: [TranslationProviderConfig.deepSeek(), _custom]);

    expect(find.text('DeepSeek'), findsOneWidget);
    expect(find.text('Custom'), findsOneWidget);
    expect(find.textContaining('deepseek-chat'), findsOneWidget);
    expect(find.textContaining('gpt-x'), findsOneWidget);
    expect(find.text(SettingsStrings.currentProvider), findsOneWidget);
    expect(find.textContaining(SettingsStrings.notConfigured), findsOneWidget);
    expect(find.textContaining(SettingsStrings.configured), findsOneWidget);
    expect(find.text(SettingsStrings.addProvider), findsOneWidget);
  });

  testWidgets('设为当前：更新当前供应商 ID 并显示提示', (tester) async {
    await pumpProviders(tester, providers: [TranslationProviderConfig.deepSeek(), _custom]);
    expect(containerOf(tester, TranslationProvidersPage).read(activeTranslationProviderIdProvider), 'deepseek');

    await tester.tap(iconButton(SettingsStrings.setActiveProvider));
    await tester.pumpAndSettle();
    expect(containerOf(tester, TranslationProvidersPage).read(activeTranslationProviderIdProvider), 'custom');
    expect(find.text(SettingsStrings.providerSetActive), findsOneWidget);

    // Banner 的自动消失依赖 3.15s 定时器，推进时间以免测试结束时仍有挂起定时器。
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
  });

  testWidgets('删除需确认，确认后从列表移除', (tester) async {
    await pumpProviders(tester, providers: [TranslationProviderConfig.deepSeek(), _custom]);
    expect(find.text('Custom'), findsOneWidget);

    await tester.tap(rowIconButton('Custom', CommonStrings.delete));
    await tester.pumpAndSettle();
    expect(find.text(SettingsStrings.deleteProviderTitle), findsOneWidget);

    // 取消：不删除。
    await tester.tap(find.text(CommonStrings.cancel));
    await tester.pumpAndSettle();
    expect(find.text('Custom'), findsOneWidget);

    await tester.tap(rowIconButton('Custom', CommonStrings.delete));
    await tester.pumpAndSettle();
    // 对话框里的“删除”按钮是唯一的文本匹配（图标按钮的 tooltip 不是 Text）。
    await tester.tap(find.text(CommonStrings.delete).last);
    await tester.pumpAndSettle();
    expect(find.text('Custom'), findsNothing);
    expect(containerOf(tester, TranslationProvidersPage).read(translationProvidersProvider), hasLength(1));
    expect(find.text(SettingsStrings.providerDeleted), findsOneWidget);

    // Banner 的自动消失依赖 3.15s 定时器，推进时间以免测试结束时仍有挂起定时器。
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
  });

  testWidgets('只剩一个供应商时没有删除入口，remove 也不会删除', (tester) async {
    await pumpProviders(tester, providers: [TranslationProviderConfig.deepSeek()]);
    expect(iconButton(CommonStrings.delete), findsNothing);
    expect(iconButton(SettingsStrings.setActiveProvider), findsNothing);

    await containerOf(tester, TranslationProvidersPage)
        .read(translationProvidersProvider.notifier)
        .remove('deepseek');
    expect(containerOf(tester, TranslationProvidersPage).read(translationProvidersProvider), hasLength(1));
  });

  testWidgets('点击行进入编辑页，添加按钮进入新建页', (tester) async {
    await pumpProviders(tester, providers: [TranslationProviderConfig.deepSeek(), _custom]);
    await tester.tap(find.text('Custom'));
    await tester.pumpAndSettle();
    expect(find.byType(TranslationProviderEditPage), findsOneWidget);
    expect(find.text(SettingsStrings.editProviderTitle), findsOneWidget);
    expect(find.text('Custom'), findsWidgets);

    await tester.tap(find.byType(AppBarActionButton).first);
    await tester.pumpAndSettle();
    expect(find.byType(TranslationProvidersPage), findsOneWidget);

    await tester.tap(find.text(SettingsStrings.addProvider));
    await tester.pumpAndSettle();
    expect(find.byType(TranslationProviderEditPage), findsOneWidget);
    expect(find.text(SettingsStrings.newProviderTitle), findsOneWidget);
  });
}
