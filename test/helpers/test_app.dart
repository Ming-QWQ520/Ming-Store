import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart'
    show WidgetTester, addTearDown, find, Finder;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:ming_store/app/l10n/app_ui_localizations.dart';
import 'package:ming_store/app/liquid_glass/liquid_glass_tier_mapper.dart';
import 'package:ming_store/app/theme/app_theme.dart';
import 'package:ming_store/core/providers/app_settings.dart';
import 'package:ming_store/core/providers/settings_provider.dart';
import 'package:prism_ui/icons/icons.dart' show Glyph, GlyphIcon;
import 'package:prism_ui/prism_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 构建带 ProviderScope、PrismApp、主题、液态玻璃与本地化的测试应用。
///
/// PrismApp 的 builder 位于 LiquidGlassScope / LiquidGlassHost / ViewScope 之内，
/// 因此 [child] 中可以直接使用 prism_ui 组件。
Future<Widget> buildTestApp({
  required Widget child,
  List<Override> overrides = const [],
  AppSettings? settings,
  LiquidGlassTier? tier,
}) async {
  SharedPreferences.setMockInitialValues(<String, Object>{
    AppSettings.storageKey: settings?.toJsonString() ?? '',
  });
  final prefs = await SharedPreferences.getInstance();
  final effectiveTier = tier ?? settings?.liquidGlassTier ?? LiquidGlassTier.standard;
  final seedColor = settings?.seedColor ?? defaultSeedColor;
  return ProviderScope(
    overrides: <Override>[
      sharedPreferencesProvider.overrideWith((ref) => prefs),
      ...overrides,
    ],
    child: PrismApp(
      theme: buildAppTheme(seedColor: seedColor, brightness: Brightness.light),
      darkTheme: buildAppTheme(seedColor: seedColor, brightness: Brightness.dark),
      themeMode: settings?.themeMode == AppThemeMode.dark
          ? ThemeMode.dark
          : ThemeMode.light,
      liquidGlass: qualityOf(effectiveTier),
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
          // Flutter 的 Tooltip / EditableText 要求 Overlay 祖先；生产环境由 Router 提供，
          // 测试中用 [_OverlayHost] 补齐，并保证重复 pump 时 child 更新生效。
          child: _OverlayHost(child: child),
        );
      },
    ),
  );
}

/// 为被测组件提供 Overlay 的宿主。
class _OverlayHost extends StatefulWidget {
  const _OverlayHost({required this.child});

  final Widget child;

  @override
  State<_OverlayHost> createState() => _OverlayHostState();
}

class _OverlayHostState extends State<_OverlayHost> {
  late final OverlayEntry _entry = OverlayEntry(builder: (_) => widget.child);

  @override
  void didUpdateWidget(_OverlayHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    _entry.markNeedsBuild();
  }

  @override
  void dispose() {
    _entry.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Overlay(initialEntries: <OverlayEntry>[_entry]);
  }
}

/// 把测试窗口设为手机尺寸（宽 400、高 900、像素比 1）。
void usePhoneWindowSize(WidgetTester tester) {
  tester.view.physicalSize = const Size(400, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

/// 找到指定 [Glyph] 的图标。
Finder findGlyph(Glyph glyph) => find.byWidgetPredicate(
  (widget) => widget is GlyphIcon && widget.glyph == glyph,
  description: 'GlyphIcon($glyph)',
);
