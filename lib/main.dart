import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ming_store/app/l10n/app_ui_localizations.dart';
import 'package:ming_store/app/liquid_glass/liquid_glass_tier_mapper.dart';
import 'package:ming_store/app/router/app_router.dart';
import 'package:ming_store/app/router/route_paths.dart';
import 'package:ming_store/app/theme/app_theme.dart';
import 'package:ming_store/app/widgets/dynamic_island.dart';
import 'package:ming_store/core/download/download_open_request.dart';
import 'package:ming_store/core/providers/app_settings.dart';
import 'package:ming_store/core/providers/settings_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  _installErrorHandlers();
  final prefs = await SharedPreferences.getInstance();
  runApp(
    ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWith((ref) => prefs)],
      child: const MingStoreApp(),
    ),
  );
}

/// 全局错误处理：统一用 debugPrint 记录，避免未捕获异常直接终止应用。
void _installErrorHandlers() {
  FlutterError.onError = (details) {
    debugPrint('Flutter 框架异常: ${details.exceptionAsString()}\n${details.stack}');
    FlutterError.presentError(details);
  };
  // 通过 WidgetsBinding 取平台分发器，避免直接依赖 dart:ui 类型。
  WidgetsBinding.instance.platformDispatcher.onError = (error, stack) {
    debugPrint('未捕获异步异常: $error\n$stack');
    return true;
  };
}

/// 应用根组件：主题（种子色 / 明暗模式）、液态玻璃档位、本地化与路由。
class MingStoreApp extends ConsumerStatefulWidget {
  const MingStoreApp({super.key});

  @override
  ConsumerState<MingStoreApp> createState() => _MingStoreAppState();
}

class _MingStoreAppState extends ConsumerState<MingStoreApp> {
  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final router = ref.watch(routerProvider);
    final seedColor = settings.seedColor;
    // 点击系统通知（汇总通知或每个任务的进度通知）时跳转到下载管理页。
    ref.listen(downloadOpenRequestProvider, (previous, next) {
      if (next.hasValue) router.go(RoutePaths.downloads);
    });
    return PrismApp(
      debugShowCheckedModeBanner: false,
      title: 'Ming-Store',
      theme: buildAppTheme(seedColor: seedColor, brightness: Brightness.light),
      darkTheme: buildAppTheme(seedColor: seedColor, brightness: Brightness.dark),
      themeMode: switch (settings.themeMode) {
        AppThemeMode.system => ThemeMode.system,
        AppThemeMode.light => ThemeMode.light,
        AppThemeMode.dark => ThemeMode.dark,
      },
      liquidGlass: qualityOf(settings.liquidGlassTier),
      locale: const Locale('zh', 'CN'),
      supportedLocales: const <Locale>[Locale('zh', 'CN'), Locale('en', 'US')],
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        AppUiLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
      ],
      // PrismApp 需要一个 home 才能构建 WidgetsApp；实际内容由 builder 中的路由接管。
      home: const SizedBox.shrink(),
      builder: (context, _) {
        final size = MediaQuery.sizeOf(context);
        return ViewScope(
          size: size,
          isMobile: size.width < 600,
          child: Stack(
            children: <Widget>[
              Router.withConfig(config: router),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: SafeArea(
                  bottom: false,
                  child: Center(child: const DynamicIsland()),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
