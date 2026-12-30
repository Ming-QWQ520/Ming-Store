import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

/// 设置页可选的 8 个主题种子色（ARGB）。
///
/// 种子色是用户选择的“输入数据”，整套配色由 prism_ui 根据它推导；
/// 首项与 `AppSettings.defaults` 的默认值一致。
const List<int> seedColorCandidates = <int>[
  0xFF2F6FED,
  0xFF007AFF,
  0xFF34C759,
  0xFFFF9500,
  0xFFFF3B30,
  0xFFAF52DE,
  0xFF00A6A6,
  0xFF8D6E63,
];

/// 默认种子色（与 AppSettings.defaults 一致）。
const int defaultSeedColor = 0xFF2F6FED;

final Map<(int, Brightness), ThemeData> _themeCache =
    <(int, Brightness), ThemeData>{};

/// 由种子色与明暗模式构造整套主题。
///
/// 使用 prism_ui 的 [seededColorScheme]（`ColorStyle.vivid`，与 FlClash 默认一致），
/// 结果按 (种子色, 明暗) 缓存，避免每次重建 App 时重复求解 HCT 调色板。
ThemeData buildAppTheme({
  required int seedColor,
  required Brightness brightness,
}) {
  return _themeCache.putIfAbsent((seedColor, brightness), () {
    final colorScheme = seededColorScheme(
      seedColor: Color(seedColor),
      brightness: brightness,
      style: ColorStyle.vivid,
    );
    return ThemeData(colorScheme: colorScheme);
  });
}
