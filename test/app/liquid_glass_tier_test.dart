import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ming_store/app/liquid_glass/liquid_glass_tier_mapper.dart';
import 'package:ming_store/app/theme/app_theme.dart';
import 'package:ming_store/core/providers/app_settings.dart';
import 'package:prism_ui/prism_ui.dart';

import 'package:ming_store/test/helpers/test_app.dart';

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
}
