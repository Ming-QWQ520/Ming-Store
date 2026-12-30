import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ming_store/app/l10n/app_ui_localizations.dart';
import 'package:ming_store/app/liquid_glass/liquid_glass_tier_mapper.dart';
import 'package:ming_store/app/router/app_pages.dart';
import 'package:ming_store/app/theme/app_theme.dart';
import 'package:ming_store/app/widgets/app_shell.dart';
import 'package:ming_store/core/providers/app_settings.dart';
import 'package:ming_store/core/providers/settings_provider.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/test_app.dart';

/// 与 MingStoreApp 相同的接线：液态玻璃档位来自设置，变化时重建 PrismApp。
class _TierDrivenApp extends ConsumerWidget {
  const _TierDrivenApp({required this.router});

  final GoRouter router;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tier = ref.watch(liquidGlassTierProvider);
    return PrismApp(
      theme: buildAppTheme(seedColor: defaultSeedColor, brightness: Brightness.light),
      liquidGlass: qualityOf(tier),
      locale: const Locale('zh', 'CN'),
      supportedLocales: const <Locale>[Locale('zh', 'CN'), Locale('en', 'US')],
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        AppUiLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
      ],
      home: const SizedBox.shrink(),
      builder: (context, _) {
        final size = MediaQuery.sizeOf(context);
        return ViewScope(
          size: size,
          isMobile: size.width < 600,
          child: Router.withConfig(config: router),
        );
      },
    );
  }
}

/// 只有一个分支（占位页面）的 Shell 路由，用于验证导航栏的材质。
GoRouter _shellRouter() => GoRouter(
  initialLocation: '/a',
  routes: <RouteBase>[
    StatefulShellRoute.indexedStack(
      pageBuilder: (context, state, navigationShell) => ShellPage(
        key: state.pageKey,
        name: state.name,
        child: AppShell(navigationShell: navigationShell),
      ),
      branches: <StatefulShellBranch>[
        StatefulShellBranch(
          routes: <RouteBase>[
            GoRoute(
              path: '/a',
              pageBuilder: (context, state) =>
                  branchPage(state, const Text('page-a')),
            ),
          ],
        ),
      ],
    ),
  ],
);

void main() {
  test('三档液态玻璃映射到 prism_ui 画质', () {
    expect(qualityOf(LiquidGlassTier.none), isNull);
    expect(qualityOf(LiquidGlassTier.standard), LiquidGlassQuality.standard);
    expect(qualityOf(LiquidGlassTier.ultra), LiquidGlassQuality.ultra);
    expect(glassEnabledOf(LiquidGlassTier.none), isFalse);
    expect(glassEnabledOf(LiquidGlassTier.standard), isTrue);
    expect(glassEnabledOf(LiquidGlassTier.ultra), isTrue);
  });

  testWidgets('档位为 none 时 LiquidGlassScope 关闭', (tester) async {
    bool? enabled;
    LiquidGlassQuality? quality;
    await tester.pumpWidget(
      await buildTestApp(
        tier: LiquidGlassTier.none,
        child: Builder(
          builder: (context) {
            enabled = LiquidGlassScope.of(context);
            quality = LiquidGlassScope.qualityOf(context);
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    expect(enabled, isFalse);
    // 关闭时 PrismApp 仍会给出默认画质，只是不绘制玻璃。
    expect(quality, LiquidGlassQuality.standard);
  });

  for (final tier in <LiquidGlassTier>[LiquidGlassTier.standard, LiquidGlassTier.ultra]) {
    testWidgets('档位为 ${tier.name} 时 LiquidGlassScope 开启且画质一致', (tester) async {
      bool? enabled;
      LiquidGlassQuality? quality;
      await tester.pumpWidget(
        await buildTestApp(
          tier: tier,
          child: Builder(
            builder: (context) {
              enabled = LiquidGlassScope.of(context);
              quality = LiquidGlassScope.qualityOf(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      expect(enabled, isTrue);
      expect(quality, qualityOf(tier));
    });
  }

  testWidgets('未显式指定档位时跟随设置中的 liquidGlassTier', (tester) async {
    bool? enabled;
    await tester.pumpWidget(
      await buildTestApp(
        settings: AppSettings.defaults().copyWith(liquidGlassTier: LiquidGlassTier.none),
        child: Builder(
          builder: (context) {
            enabled = LiquidGlassScope.of(context);
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    expect(enabled, isFalse);
  });

  test('buildAppTheme 按种子色与明暗生成不同配色，并按输入缓存', () {
    final light = buildAppTheme(seedColor: 0xFF2F6FED, brightness: Brightness.light);
    final dark = buildAppTheme(seedColor: 0xFF2F6FED, brightness: Brightness.dark);
    final otherSeed = buildAppTheme(seedColor: 0xFF34C759, brightness: Brightness.light);

    expect(light.brightness, Brightness.light);
    expect(dark.brightness, Brightness.dark);
    expect(light.colorScheme.primary, isNot(dark.colorScheme.primary));
    expect(light.colorScheme.primary, isNot(otherSeed.colorScheme.primary));
    expect(seedColorCandidates, hasLength(8));
    expect(seedColorCandidates.toSet(), hasLength(8));
    expect(seedColorCandidates, contains(AppSettings.defaults().seedColor));
    expect(buildAppTheme(seedColor: 0xFF2F6FED, brightness: Brightness.light), same(light));
    expect(light.scaffoldBackgroundColor, isNot(dark.scaffoldBackgroundColor));
  });

  testWidgets('切换液态玻璃档位会改变底部导航栏的材质', (tester) async {
    usePhoneWindowSize(tester);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    final router = _shellRouter();
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          sharedPreferencesProvider.overrideWith((ref) => prefs),
        ],
        child: _TierDrivenApp(router: router),
      ),
    );
    await tester.pumpAndSettle();

    Finder dockGlass() => find.descendant(
      of: find.byType(NavigationDock),
      matching: find.byType(LiquidGlass),
    );
    BuildContext dockContext() => tester.element(find.byType(NavigationDock));

    // 默认「标准」：导航栏由 LiquidGlass 绘制玻璃材质。
    expect(dockGlass(), findsOneWidget);
    expect(LiquidGlassScope.of(dockContext()), isTrue);
    expect(LiquidGlassScope.qualityOf(dockContext()), LiquidGlassQuality.standard);

    final container = ProviderScope.containerOf(tester.element(find.byType(AppShell)));
    final notifier = container.read(settingsProvider.notifier);

    await notifier.setLiquidGlassTier(LiquidGlassTier.ultra);
    await tester.pumpAndSettle();
    expect(dockGlass(), findsOneWidget);
    expect(LiquidGlassScope.qualityOf(dockContext()), LiquidGlassQuality.ultra);

    // 「无」：不再绘制玻璃，导航栏退化为实色悬浮栏。
    await notifier.setLiquidGlassTier(LiquidGlassTier.none);
    await tester.pumpAndSettle();
    expect(dockGlass(), findsNothing);
    expect(LiquidGlassScope.of(dockContext()), isFalse);

    await notifier.setLiquidGlassTier(LiquidGlassTier.standard);
    await tester.pumpAndSettle();
    expect(dockGlass(), findsOneWidget);
    expect(LiquidGlassScope.qualityOf(dockContext()), LiquidGlassQuality.standard);
  });
}
