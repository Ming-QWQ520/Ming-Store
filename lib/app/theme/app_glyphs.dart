import 'dart:math' as math;

import 'package:prism_ui/icons/glyph.dart';
import 'package:prism_ui/icons/glyphs.dart';

/// 本项目使用的图标（24 网格描边图标，全部为 [Glyph] 常量）。
///
/// 移植自 FlClash 的 `app_glyphs.dart`（GPL-3.0），命名与原定义对应；
/// GitHub 相关的 fork / branch / pullRequest / folder / pause / users 为本项目
/// 在同一网格上按相同规则（圆节点用 [GlyphCircle]、连线不伸入空心节点）新绘。
abstract final class AppGlyphs {
  // ---- 底部导航 ----
  static const feed = Glyph([
    GlyphBox(3.5, 3.5, 10.5, 11.5, 2),
    GlyphBox(13.5, 3.5, 20.5, 9.5, 2),
    GlyphBox(3.5, 14.5, 10.5, 20.5, 2),
    GlyphBox(13.5, 12.5, 20.5, 20.5, 2),
  ]);

  static const search = Glyphs.search;

  static const download = Glyph([
    GlyphPath(
      'M7 19.4A4.2 4.2 0 0 1 5.06 11.47A6 6 0 1 1 16.95 9.83A4.8 4.8 0 0 1 16.4 19.4Z',
    ),
    GlyphPolyline([GlyphVertex(12, 8.4), GlyphVertex(12, 16)], role: GlyphRole.detail),
    GlyphPolyline([GlyphVertex(9, 13), GlyphVertex(12, 16, 0.4), GlyphVertex(15, 13)], role: GlyphRole.detail),
  ]);

  static const library = Glyph([
    GlyphPolyline(
      [GlyphVertex(12, 5, 1), GlyphVertex(20, 9, 1), GlyphVertex(12, 13, 1), GlyphVertex(4, 9, 1)],
      closed: true,
      role: GlyphRole.line,
    ),
    GlyphPolyline([GlyphVertex(4, 15), GlyphVertex(12, 19, 1), GlyphVertex(20, 15)], role: GlyphRole.line),
  ]);

  static const settings = Glyph([
    GlyphPolyline([
      GlyphVertex(9.87, 5.44, 0.6), GlyphVertex(10.09, 3, 0.9), GlyphVertex(13.91, 3, 0.9),
      GlyphVertex(14.13, 5.44, 0.6), GlyphVertex(16.62, 6.87, 0.6), GlyphVertex(18.84, 5.84, 0.9),
      GlyphVertex(20.75, 9.16, 0.9), GlyphVertex(18.75, 10.57, 0.6), GlyphVertex(18.75, 13.43, 0.6),
      GlyphVertex(20.75, 14.84, 0.9), GlyphVertex(18.84, 18.16, 0.9), GlyphVertex(16.62, 17.13, 0.6),
      GlyphVertex(14.13, 18.56, 0.6), GlyphVertex(13.91, 21, 0.9), GlyphVertex(10.09, 21, 0.9),
      GlyphVertex(9.87, 18.56, 0.6), GlyphVertex(7.38, 17.13, 0.6), GlyphVertex(5.16, 18.16, 0.9),
      GlyphVertex(3.25, 14.84, 0.9), GlyphVertex(5.25, 13.43, 0.6), GlyphVertex(5.25, 10.57, 0.6),
      GlyphVertex(3.25, 9.16, 0.9), GlyphVertex(5.16, 5.84, 0.9), GlyphVertex(7.38, 6.87, 0.6),
    ], closed: true),
    GlyphCircle(12, 12, 3, role: GlyphRole.detail),
  ]);

  // ---- 操作 ----
  static const refresh = Glyph([
    GlyphArc(12, 12, 7.78, math.pi * 0.19, math.pi * 1.666, role: GlyphRole.line),
    GlyphPolyline([GlyphVertex(19, 5), GlyphVertex(19, 8.6, 0.4), GlyphVertex(15.4, 8.6)], role: GlyphRole.line),
  ]);

  static const add = Glyph([
    GlyphPolyline([GlyphVertex(12, 5), GlyphVertex(12, 19)], role: GlyphRole.line),
    GlyphPolyline([GlyphVertex(5, 12), GlyphVertex(19, 12)], role: GlyphRole.line),
  ]);

  static const edit = Glyph([
    GlyphPolyline([
      GlyphVertex(4, 20, 1), GlyphVertex(8.75, 18.75, 1), GlyphVertex(20.25, 7.25, 1.5),
      GlyphVertex(16.75, 3.75, 1.5), GlyphVertex(5.25, 15.25, 1),
    ], closed: true),
    GlyphPolyline([GlyphVertex(13.25, 7.25), GlyphVertex(16.75, 10.75)], role: GlyphRole.detail),
  ]);

  static const delete = Glyph([
    GlyphPolyline([
      GlyphVertex(5.8, 6.8), GlyphVertex(18.2, 6.8), GlyphVertex(17.2, 21, 2.5), GlyphVertex(6.8, 21, 2.5),
    ], closed: true),
    GlyphPolyline([GlyphVertex(10, 10.5), GlyphVertex(10, 17.5)], role: GlyphRole.detail),
    GlyphPolyline([GlyphVertex(14, 10.5), GlyphVertex(14, 17.5)], role: GlyphRole.detail),
    GlyphPolyline([GlyphVertex(3.8, 6.8), GlyphVertex(20.2, 6.8)], role: GlyphRole.line),
    GlyphPolyline([GlyphVertex(9, 6.8), GlyphVertex(9, 3.2, 1.4), GlyphVertex(15, 3.2, 1.4), GlyphVertex(15, 6.8)], role: GlyphRole.line),
  ]);

  static const copy = Glyphs.copy;

  static const close = Glyphs.close;

  static const check = Glyphs.check;

  static const checkCircle = Glyph([
    GlyphCircle(12, 12, 8.8),
    GlyphPolyline([GlyphVertex(7.59, 12.3), GlyphVertex(10.49, 15.2), GlyphVertex(16.41, 8.79)], role: GlyphRole.detail),
  ]);

  static const more = Glyphs.more;

  static const moreCircle = Glyph([
    GlyphCircle(12, 12, 8.8),
    GlyphCircle(7.4, 12, 1.4, role: GlyphRole.detail, solid: true),
    GlyphCircle(12, 12, 1.4, role: GlyphRole.detail, solid: true),
    GlyphCircle(16.6, 12, 1.4, role: GlyphRole.detail, solid: true),
  ]);

  static const openExternal = Glyph([
    GlyphBox(3, 3, 21, 21, 3),
    GlyphPolyline([GlyphVertex(7.6, 16.4), GlyphVertex(16.4, 7.6)], role: GlyphRole.detail),
    GlyphPolyline([GlyphVertex(11, 7.6), GlyphVertex(16.4, 7.6, 0.4), GlyphVertex(16.4, 13)], role: GlyphRole.detail),
  ]);

  static const link = Glyph([
    GlyphPath('M11.01 8.46L14.55 4.93A3.2 3.2 0 0 1 19.07 9.45L15.54 12.99', role: GlyphRole.line),
    GlyphPath('M12.99 15.54L9.45 19.07A3.2 3.2 0 0 1 4.93 14.55L8.46 11.01', role: GlyphRole.line),
    GlyphPolyline([GlyphVertex(9.17, 14.83), GlyphVertex(14.83, 9.17)], role: GlyphRole.line),
  ]);

  static const pin = Glyphs.pin;

  // ---- 方向 ----
  static const arrowBack = Glyphs.arrowBack;

  static const arrowUp = Glyph([
    GlyphPolyline([GlyphVertex(12, 5), GlyphVertex(12, 19)], role: GlyphRole.line),
    GlyphPolyline([GlyphVertex(5.5, 11.5), GlyphVertex(12, 5, 0.4), GlyphVertex(18.5, 11.5)], role: GlyphRole.line),
  ]);

  static const arrowDown = Glyph([
    GlyphPolyline([GlyphVertex(12, 5), GlyphVertex(12, 19)], role: GlyphRole.line),
    GlyphPolyline([GlyphVertex(5.5, 12.5), GlyphVertex(12, 19, 0.4), GlyphVertex(18.5, 12.5)], role: GlyphRole.line),
  ]);

  static const chevronBack = Glyphs.chevronBack;

  static const chevronForward = Glyphs.chevronForward;

  static const chevronDown = Glyphs.chevronDown;

  static const chevronUp = Glyph([
    GlyphPolyline([GlyphVertex(5.5, 15.25), GlyphVertex(12, 8.75, 0.4), GlyphVertex(18.5, 15.25)], role: GlyphRole.line),
  ]);

  // ---- 仓库 / Git ----
  static const star = Glyph([
    GlyphPolyline([
      GlyphVertex(12, 3.2, 1.2), GlyphVertex(14.41, 9.48, 0.6), GlyphVertex(21.13, 9.83, 1.2),
      GlyphVertex(15.9, 14.07, 0.6), GlyphVertex(17.64, 20.57, 1.2), GlyphVertex(12, 16.9, 0.6),
      GlyphVertex(6.36, 20.57, 1.2), GlyphVertex(8.1, 14.07, 0.6), GlyphVertex(2.87, 9.83, 1.2),
      GlyphVertex(9.59, 9.48, 0.6),
    ], closed: true),
  ]);

  /// git fork：顶部节点分叉到下方两个节点。
  static const fork = Glyph([
    GlyphCircle(12, 5.2, 2.3),
    GlyphCircle(5.2, 18.8, 2.3),
    GlyphCircle(18.8, 18.8, 2.3),
    GlyphPolyline([GlyphVertex(12, 8.5), GlyphVertex(12, 13.6)], role: GlyphRole.line),
    GlyphPolyline([GlyphVertex(7.74, 16.86), GlyphVertex(12, 13.6, 1), GlyphVertex(16.26, 16.86)], role: GlyphRole.line),
  ]);

  /// git branch：左侧两个节点相连，右侧节点折回主线。
  static const branch = Glyph([
    GlyphCircle(6, 5.4, 2.3),
    GlyphCircle(6, 18.6, 2.3),
    GlyphCircle(18, 7.4, 2.3),
    GlyphPolyline([GlyphVertex(6, 8.5), GlyphVertex(6, 15.5)], role: GlyphRole.line),
    GlyphPolyline([GlyphVertex(18, 10.5), GlyphVertex(18, 13.2, 2), GlyphVertex(6, 13.2)], role: GlyphRole.line),
  ]);

  /// pull request：带箭头的分支合并。
  static const pullRequest = Glyph([
    GlyphCircle(6, 5.4, 2.3),
    GlyphCircle(6, 18.6, 2.3),
    GlyphCircle(18, 18.6, 2.3),
    GlyphPolyline([GlyphVertex(6, 8.5), GlyphVertex(6, 15.5)], role: GlyphRole.line),
    GlyphPolyline([GlyphVertex(13.6, 5.4), GlyphVertex(18, 5.4, 2), GlyphVertex(18, 15.5)], role: GlyphRole.line),
    GlyphPolyline([GlyphVertex(15.8, 3.2), GlyphVertex(13.6, 5.4, 0.4), GlyphVertex(15.8, 7.6)], role: GlyphRole.line),
  ]);

  static const issues = Glyph([
    GlyphCircle(12, 12, 8.8),
    GlyphCircle(12, 7.5, 1.4, role: GlyphRole.detail, solid: true),
    GlyphPolyline([GlyphVertex(12, 11.8), GlyphVertex(12, 16.7)], role: GlyphRole.detail),
  ]);

  static const code = Glyph([
    GlyphPolyline([GlyphVertex(7.5, 7.5), GlyphVertex(3, 12, 0.5), GlyphVertex(7.5, 16.5)], role: GlyphRole.line),
    GlyphPolyline([GlyphVertex(16.5, 7.5), GlyphVertex(21, 12, 0.5), GlyphVertex(16.5, 16.5)], role: GlyphRole.line),
    GlyphPolyline([GlyphVertex(13.8, 5), GlyphVertex(10.2, 19)], role: GlyphRole.line),
  ]);

  static const commit = Glyph([
    GlyphCircle(12, 12, 3.2),
    GlyphPolyline([GlyphVertex(12, 3), GlyphVertex(12, 8.2)], role: GlyphRole.line),
    GlyphPolyline([GlyphVertex(12, 15.8), GlyphVertex(12, 21)], role: GlyphRole.line),
  ]);

  static const actions = Glyph([
    GlyphPolyline([
      GlyphVertex(8.4, 2.8, 2), GlyphVertex(16.8, 2.8, 2), GlyphVertex(13.8, 9.4, 1.2),
      GlyphVertex(19.2, 9.4, 2.2), GlyphVertex(9.4, 21.2, 4.2), GlyphVertex(11, 13.6, 1.2),
      GlyphVertex(5.2, 13.6, 2.2),
    ], closed: true),
  ]);

  static const clock = Glyph([
    GlyphCircle(12, 12, 8.8),
    GlyphPolyline([GlyphVertex(12, 7.2), GlyphVertex(12, 12, 0.6), GlyphVertex(15.2, 14)], role: GlyphRole.detail),
  ]);

  static const language = Glyph([
    GlyphPolyline([
      GlyphVertex(3.2, 3.9, 3), GlyphVertex(20.8, 3.9, 3), GlyphVertex(20.8, 17.5, 3),
      GlyphVertex(10, 17.5, 0.8), GlyphVertex(6.2, 21, 0.6), GlyphVertex(6.2, 17.5, 0.6),
      GlyphVertex(3.2, 17.5, 3),
    ], closed: true),
    GlyphPolyline([GlyphVertex(8.6, 14.1), GlyphVertex(12, 7.3, 0.4), GlyphVertex(15.4, 14.1)], role: GlyphRole.detail),
    GlyphPolyline([GlyphVertex(9.85, 11.6), GlyphVertex(14.15, 11.6)], role: GlyphRole.detail),
  ]);

  static const verified = Glyph([
    GlyphPolyline([
      GlyphVertex(12, 2.9, 1.5), GlyphVertex(19.6, 5.5, 2), GlyphVertex(19.6, 12.5, 5),
      GlyphVertex(12, 21.1, 2.5), GlyphVertex(4.4, 12.5, 5), GlyphVertex(4.4, 5.5, 2),
    ], closed: true),
    GlyphPolyline([GlyphVertex(8.7, 11.8), GlyphVertex(11, 14.1), GlyphVertex(15.3, 9.6)], role: GlyphRole.detail),
  ]);

  // ---- 用户 ----
  static const user = Glyph([
    GlyphCircle(12, 12, 8.8),
    GlyphCircle(12, 9.4, 2.8, role: GlyphRole.detail),
    GlyphArc(12, 22.6, 7, math.pi * -0.8087, math.pi * 0.6173, role: GlyphRole.detail),
  ]);

  /// 多个用户：前景人物为实心主体，背景人物以细节描边表示。
  static const users = Glyph([
    GlyphCircle(9, 8.4, 3.4),
    GlyphArc(9, 21.6, 7.4, math.pi * -0.8087, math.pi * 0.6173),
    GlyphCircle(17.2, 9.6, 2.6, role: GlyphRole.detail),
    GlyphArc(17.2, 20.6, 6, math.pi * -0.55, math.pi * 0.45, role: GlyphRole.detail),
  ]);

  // ---- 文件 ----
  static const file = Glyph([
    GlyphPolyline([
      GlyphVertex(5, 3, 2.5), GlyphVertex(13.5, 3, 1), GlyphVertex(19, 8.5, 1),
      GlyphVertex(19, 21, 2.5), GlyphVertex(5, 21, 2.5),
    ], closed: true),
    GlyphPolyline([GlyphVertex(13.5, 3.2), GlyphVertex(13.5, 8.5, 1.5), GlyphVertex(18.8, 8.5)], role: GlyphRole.detail),
    GlyphPolyline([GlyphVertex(12, 17.6), GlyphVertex(12, 11.4)], role: GlyphRole.detail),
    GlyphPolyline([GlyphVertex(9, 14.4), GlyphVertex(12, 11.4, 0.4), GlyphVertex(15, 14.4)], role: GlyphRole.detail),
  ]);

  static const folder = Glyph([
    GlyphPolyline([
      GlyphVertex(3, 19.2, 2.6), GlyphVertex(3, 5.6, 2.6), GlyphVertex(9.2, 5.6, 1.6),
      GlyphVertex(11.2, 8, 1.2), GlyphVertex(21, 8, 2.6), GlyphVertex(21, 19.2, 2.6),
    ], closed: true),
  ]);

  // ---- 状态 ----
  static const warning = Glyph([
    GlyphPolyline([
      GlyphVertex(12, 1.6, 3), GlyphVertex(21.9, 20.3, 2.5), GlyphVertex(2.1, 20.3, 2.5),
    ], closed: true),
    GlyphPolyline([GlyphVertex(12, 9), GlyphVertex(12, 12.1)], role: GlyphRole.detail),
    GlyphCircle(12, 16.2, 1.4, role: GlyphRole.detail, solid: true),
  ]);

  static const error = Glyph([
    GlyphCircle(12, 12, 8.8),
    GlyphPolyline([GlyphVertex(12, 7.3), GlyphVertex(12, 12.2)], role: GlyphRole.detail),
    GlyphCircle(12, 16.5, 1.4, role: GlyphRole.detail, solid: true),
  ]);

  // ---- 密钥 ----
  static const key = Glyph([
    GlyphCircle(9.27, 7.99, 5),
    GlyphCircle(9.27, 7.99, 1.4, role: GlyphRole.detail, solid: true),
    GlyphPolyline([GlyphVertex(12.8, 11.53), GlyphVertex(19.73, 18.46, 0.8), GlyphVertex(17.19, 21.01)], role: GlyphRole.line),
    GlyphPolyline([GlyphVertex(17.19, 15.91), GlyphVertex(15.07, 18.04)], role: GlyphRole.line),
  ]);

  static const lock = Glyph([
    GlyphBox(5, 10.5, 19, 20.8, 2.5),
    GlyphPath('M8.5 10.5V7A3.5 3.5 0 0 1 15.5 7V10.5', role: GlyphRole.line),
    GlyphPolyline([GlyphVertex(12, 14.4), GlyphVertex(12, 17)], role: GlyphRole.detail),
  ]);

  static const eye = Glyphs.eye;

  static const eyeOff = Glyphs.eyeOff;

  // ---- 列表工具 ----
  static const appsList = Glyph([
    GlyphBox(3.5, 3.3, 6.9, 6.7, 1),
    GlyphBox(3.5, 10.3, 6.9, 13.7, 1),
    GlyphBox(3.5, 17.3, 6.9, 20.7, 1),
    GlyphPolyline([GlyphVertex(10.5, 5), GlyphVertex(20.5, 5)], role: GlyphRole.line),
    GlyphPolyline([GlyphVertex(10.5, 12), GlyphVertex(20.5, 12)], role: GlyphRole.line),
    GlyphPolyline([GlyphVertex(10.5, 19), GlyphVertex(20.5, 19)], role: GlyphRole.line),
  ]);

  static const sort = Glyphs.sort;

  static const filter = Glyph([
    GlyphPolyline([GlyphVertex(4, 7), GlyphVertex(20, 7)], role: GlyphRole.line),
    GlyphPolyline([GlyphVertex(7, 12), GlyphVertex(17, 12)], role: GlyphRole.line),
    GlyphPolyline([GlyphVertex(10, 17), GlyphVertex(14, 17)], role: GlyphRole.line),
  ]);

  // ---- 播放控制 ----
  static const pause = Glyph([
    GlyphBox(6.4, 5, 10, 19, 1.6),
    GlyphBox(14, 5, 17.6, 19, 1.6),
  ]);

  static const play = Glyph([
    GlyphPolyline([GlyphVertex(8.3, 5.6, 1.2), GlyphVertex(18.8, 12, 1.2), GlyphVertex(8.3, 18.4, 1.2)], closed: true),
  ]);
}
