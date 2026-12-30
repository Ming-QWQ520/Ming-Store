import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ming_store/core/providers/app_settings.dart';
import 'package:ming_store/core/providers/settings_provider.dart';
import 'package:ming_store/core/translation/translation_models.dart';
import 'package:ming_store/core/translation/translation_providers_notifier.dart';
import 'package:ming_store/features/settings/application/package_info_provider.dart';
import 'package:ming_store/features/settings/l10n/settings_strings.dart';
import 'package:ming_store/features/settings/presentation/settings_page.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:prism_ui/prism_ui.dart';

import '../../helpers/test_app.dart';

void main() {
  PackageInfo fakeInfo() => PackageInfo(
    appName: 'Ming-Store',
    packageName: 'com.ming.store',
    version: '1.2.3',
    buildNumber: '4',
  );

  Future<void> pumpSettings(
    WidgetTester tester, {
    AppSettings? settings,
    Size size = const Size(400, 900),
  }) async {
    usePhoneWindowSize(tester);
    tester.view.physicalSize = size;
    await tester.pumpWidget(
      await buildTestApp(
        settings: settings,
        child: const SettingsPage(),
        overrides: [
          packageInfoProvider.overrideWith((ref) async => fakeInfo()),
          translationProvidersProvider.overrideWithBuild(
            (ref, _) => <TranslationProviderConfig>[TranslationProviderConfig.deepSeek()],
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
  }

  AppSettings readSettings(WidgetTester tester) => ProviderScope.containerOf(
    tester.element(find.byType(SettingsPage)),
  ).read(settingsProvider);

  /// 把目标滚动到可见范围（设置页较长，手机窗口可能放不下后面的分组）。
  Future<void> reveal(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(
      finder,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
  }

  Finder switchOf(String title) => find.descendant(
    of: find.widgetWithText(DecorationListItem, title),
    matching: find.byType(Switch),
  );

  testWidgets('渲染五个分组标题、版本号与当前翻译供应商', (tester) async {
    // 用足够高的窗口一次容纳全部分组。
    await pumpSettings(tester, size: const Size(500, 2400));
    for (final title in <String>[
      SettingsStrings.appearance,
      SettingsStrings.network,
      SettingsStrings.download,
      SettingsStrings.translation,
      SettingsStrings.about,
    ]) {
      expect(find.text(title), findsOneWidget, reason: title);
    }
    expect(find.byType(InfoHeader), findsNWidgets(5));
    expect(find.text('1.2.3 (4)'), findsOneWidget);
    expect(find.text(SettingsStrings.licenseName), findsOneWidget);
    expect(find.textContaining('DeepSeek'), findsOneWidget);
    expect(find.textContaining(SettingsStrings.keyMissing), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('切换液态玻璃档位后设置随之变化', (tester) async {
    await pumpSettings(tester);
    expect(readSettings(tester).liquidGlassTier, LiquidGlassTier.standard);

    await reveal(tester, find.text(SettingsStrings.liquidGlassUltra));
    await tester.tap(find.text(SettingsStrings.liquidGlassUltra));
    await tester.pumpAndSettle();
    expect(readSettings(tester).liquidGlassTier, LiquidGlassTier.ultra);

    await reveal(tester, find.text(SettingsStrings.liquidGlassNone));
    await tester.tap(find.text(SettingsStrings.liquidGlassNone));
    await tester.pumpAndSettle();
    expect(readSettings(tester).liquidGlassTier, LiquidGlassTier.none);
  });

  testWidgets('切换主题模式', (tester) async {
    await pumpSettings(tester);
    await reveal(tester, find.text(AppThemeMode.dark.label));
    await tester.tap(find.text(AppThemeMode.dark.label));
    await tester.pumpAndSettle();
    expect(readSettings(tester).themeMode, AppThemeMode.dark);
    await reveal(tester, find.text(AppThemeMode.system.label));
    await tester.tap(find.text(AppThemeMode.system.label));
    await tester.pumpAndSettle();
    expect(readSettings(tester).themeMode, AppThemeMode.system);
  });

  testWidgets('选择主题色', (tester) async {
    await pumpSettings(tester);
    const target = 0xFF34C759;
    expect(readSettings(tester).seedColor, isNot(target));

    final swatch = find.byWidgetPredicate(
      (widget) => widget is Semantics && widget.properties.label == const Color(target).hex,
    );
    await reveal(tester, swatch);
    await tester.tap(swatch);
    await tester.pumpAndSettle();
    expect(readSettings(tester).seedColor, target);
  });

  testWidgets('开关切换：gh-proxy、灵动岛、自动翻译', (tester) async {
    await pumpSettings(tester);
    final initial = readSettings(tester);
    expect(initial.useGhProxy, isTrue);
    expect(initial.dynamicIslandEnabled, isTrue);
    expect(initial.autoTranslate, isTrue);

    await reveal(tester, switchOf(SettingsStrings.useGhProxy));
    await tester.tap(switchOf(SettingsStrings.useGhProxy));
    await tester.pumpAndSettle();
    expect(readSettings(tester).useGhProxy, isFalse);

    await reveal(tester, switchOf(SettingsStrings.dynamicIsland));
    await tester.tap(switchOf(SettingsStrings.dynamicIsland));
    await tester.pumpAndSettle();
    expect(readSettings(tester).dynamicIslandEnabled, isFalse);

    // 点击整行同样可以切换。
    await reveal(tester, find.text(SettingsStrings.autoTranslate));
    await tester.tap(find.text(SettingsStrings.autoTranslate));
    await tester.pumpAndSettle();
    expect(readSettings(tester).autoTranslate, isFalse);
  });

  testWidgets('首页每次加载数量在 10–20 之间', (tester) async {
    await pumpSettings(tester);
    expect(readSettings(tester).feedPageSize, 15);
    expect(find.text(SettingsStrings.feedPageSizeValue(15)), findsOneWidget);

    final slider = tester.widget<Slider>(find.byType(Slider));
    expect(slider.min, 10);
    expect(slider.max, 20);
    // 点击滑杆最右端：取值到最大值（先滚动到可见范围，避免被手机窗口高度裁掉）。
    await reveal(tester, find.byType(Slider));
    final rect = tester.getRect(find.byType(Slider));
    await tester.tapAt(Offset(rect.right - 8, rect.center.dy));
    await tester.pumpAndSettle();
    expect(readSettings(tester).feedPageSize, 20);
    expect(find.text(SettingsStrings.feedPageSizeValue(20)), findsOneWidget);
  });
}
