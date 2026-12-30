import 'package:prism_ui/prism_ui.dart';

import 'package:ming_store/core/providers/app_settings.dart';

/// 把设置中的三档液态玻璃映射为 prism_ui 的画质档位；`none` 返回 null（不绘制玻璃）。
LiquidGlassQuality? qualityOf(LiquidGlassTier tier) => switch (tier) {
  LiquidGlassTier.none => null,
  LiquidGlassTier.standard => LiquidGlassQuality.standard,
  LiquidGlassTier.ultra => LiquidGlassQuality.ultra,
};

/// 该档位是否开启玻璃效果（standard / ultra 均开启）。
bool glassEnabledOf(LiquidGlassTier tier) => tier != LiquidGlassTier.none;
