import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ming_store/core/providers/app_settings.dart';

/// SharedPreferences 实例 Provider。
///
/// 在 `main()` 中完成初始化后通过 `overrideWith` 注入，避免 UI 层处理异步初始化。
final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError(
    'sharedPreferencesProvider 必须在 main() 或测试中通过 overrideWith 注入',
  );
});

/// 全局设置 Notifier：同步状态 + 持久化。
class SettingsNotifier extends Notifier<AppSettings> {
  @override
  AppSettings build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    return AppSettings.fromJsonString(prefs.getString(AppSettings.storageKey));
  }

  Future<void> _update(AppSettings next) async {
    if (next == state) return;
    state = next;
    unawaited(_persist(next));
  }

  Future<void> _persist(AppSettings next) async {
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setString(AppSettings.storageKey, next.toJsonString());
  }

  Future<void> setLiquidGlassTier(LiquidGlassTier tier) =>
      _update(state.copyWith(liquidGlassTier: tier));

  Future<void> setDynamicIslandEnabled(bool enabled) =>
      _update(state.copyWith(dynamicIslandEnabled: enabled));

  Future<void> setUseGhProxy(bool enabled) =>
      _update(state.copyWith(useGhProxy: enabled));

  Future<void> setAutoTranslate(bool enabled) =>
      _update(state.copyWith(autoTranslate: enabled));

  Future<void> setPreferTranslatedReadme(bool enabled) =>
      _update(state.copyWith(preferTranslatedReadme: enabled));

  Future<void> setActiveTranslationProviderId(String id) =>
      _update(state.copyWith(activeTranslationProviderId: id));

  Future<void> setThemeMode(AppThemeMode mode) =>
      _update(state.copyWith(themeMode: mode));

  Future<void> setSeedColor(int argb) => _update(state.copyWith(seedColor: argb));

  Future<void> setFeedPageSize(int size) =>
      _update(state.copyWith(feedPageSize: size.clamp(10, 20)));

  Future<void> setGithubToken(String token) =>
      _update(state.copyWith(githubToken: token.trim()));

  /// 恢复默认设置。
  Future<void> reset() => _update(AppSettings.defaults());
}

/// 全局设置 Provider。
final settingsProvider = NotifierProvider<SettingsNotifier, AppSettings>(
  SettingsNotifier.new,
);

/// 常用派生 Provider：避免在 Widget 中反复 select。
final liquidGlassTierProvider = Provider<LiquidGlassTier>(
  (ref) => ref.watch(settingsProvider.select((s) => s.liquidGlassTier)),
);

final useGhProxyProvider = Provider<bool>(
  (ref) => ref.watch(settingsProvider.select((s) => s.useGhProxy)),
);

final dynamicIslandEnabledProvider = Provider<bool>(
  (ref) => ref.watch(settingsProvider.select((s) => s.dynamicIslandEnabled)),
);

final activeTranslationProviderIdProvider = Provider<String>(
  (ref) => ref.watch(
    settingsProvider.select((s) => s.activeTranslationProviderId),
  ),
);

final autoTranslateProvider = Provider<bool>(
  (ref) => ref.watch(settingsProvider.select((s) => s.autoTranslate)),
);
