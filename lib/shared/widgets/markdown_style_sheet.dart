import 'package:flutter/widgets.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:prism_ui/prism_ui.dart';

/// 用 prism 主题的文本样式构造 Markdown 样式表（不依赖 Material Theme）。
///
/// flutter_markdown 默认会从 Material `Theme` 取兜底样式，这里把每个字段都显式
/// 覆盖为主题推导值，保证明暗模式与种子色变化时 Markdown 同步变化。
MarkdownStyleSheet buildMarkdownStyleSheet(BuildContext context) {
  final theme = Theme.of(context);
  final colorScheme = theme.colorScheme;
  final body = theme.bodyTextStyle;
  final display = theme.displayTextStyle;
  final divider = colorScheme.onSurface.withValues(alpha: 0.14);

  TextStyle sized(
    TextStyle base,
    double size,
    double leading, {
    FontWeight? weight,
    Color? color,
  }) => base.copyWith(
    fontSize: size,
    height: leading / size,
    fontWeight: weight,
    letterSpacing: 0,
    color: color,
  );

  final paragraph = sized(body, 16, 24);
  final inlineCode = paragraph.copyWith(
    fontFamily: 'monospace',
    fontSize: 14,
    height: 20 / 14,
    backgroundColor: colorScheme.surfaceContainerHighest,
  );
  final headingColor = colorScheme.onSurface;

  return MarkdownStyleSheet(
    a: TextStyle(
      color: colorScheme.primary,
      decoration: TextDecoration.underline,
      decorationColor: colorScheme.primary,
    ),
    p: paragraph,
    pPadding: EdgeInsets.zero,
    code: inlineCode,
    h1: sized(display, 28, 34, weight: FontWeight.w700, color: headingColor),
    h1Padding: const EdgeInsets.only(top: 20, bottom: 8),
    h2: sized(display, 22, 28, weight: FontWeight.w700, color: headingColor),
    h2Padding: const EdgeInsets.only(top: 18, bottom: 6),
    h3: sized(display, 20, 25, weight: FontWeight.w600, color: headingColor),
    h3Padding: const EdgeInsets.only(top: 16, bottom: 6),
    h4: sized(display, 17, 22, weight: FontWeight.w600, color: headingColor),
    h4Padding: const EdgeInsets.only(top: 14, bottom: 4),
    h5: sized(body, 15, 20, weight: FontWeight.w600, color: headingColor),
    h5Padding: const EdgeInsets.only(top: 12, bottom: 4),
    h6: sized(
      body,
      13,
      18,
      weight: FontWeight.w600,
      color: colorScheme.onSurfaceVariant,
    ),
    h6Padding: const EdgeInsets.only(top: 12, bottom: 4),
    em: const TextStyle(fontStyle: FontStyle.italic),
    strong: const TextStyle(fontWeight: FontWeight.w600),
    del: TextStyle(
      decoration: TextDecoration.lineThrough,
      color: colorScheme.onSurfaceVariant,
    ),
    blockquote: paragraph.copyWith(color: colorScheme.onSurfaceVariant),
    blockquotePadding: const EdgeInsets.only(left: 14, top: 2, bottom: 2),
    blockquoteDecoration: BoxDecoration(
      border: Border(
        left: BorderSide(color: colorScheme.outlineVariant, width: 3),
      ),
    ),
    img: paragraph,
    checkbox: paragraph.copyWith(color: colorScheme.primary),
    blockSpacing: 8,
    listIndent: 24,
    listBullet: paragraph.copyWith(color: colorScheme.onSurfaceVariant),
    listBulletPadding: const EdgeInsets.only(right: 4),
    tableHead: const TextStyle(fontWeight: FontWeight.w600),
    tableBody: paragraph,
    tableHeadAlign: TextAlign.start,
    tablePadding: const EdgeInsets.only(top: 4, bottom: 4),
    tableBorder: TableBorder.all(color: divider),
    tableColumnWidth: const FlexColumnWidth(),
    tableScrollbarThumbVisibility: false,
    tableCellsPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    tableCellsDecoration: BoxDecoration(
      border: Border(bottom: BorderSide(color: divider)),
    ),
    codeblockPadding: const EdgeInsets.all(12),
    codeblockDecoration: BoxDecoration(
      color: colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(8),
    ),
    horizontalRuleDecoration: BoxDecoration(
      border: Border(top: BorderSide(color: divider)),
    ),
    textScaler: MediaQuery.textScalerOf(context),
  );
}
