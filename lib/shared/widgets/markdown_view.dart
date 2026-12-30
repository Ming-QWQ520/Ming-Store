import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import 'package:ming_store/shared/widgets/external_link.dart';
import 'package:ming_store/shared/widgets/gh_image.dart';
import 'package:ming_store/shared/widgets/markdown_code_builder.dart';
import 'package:ming_store/shared/widgets/markdown_style_sheet.dart';

/// README / Issue / PR 正文的 Markdown 渲染。
///
/// - 链接：外部浏览器打开；相对链接按 owner/repo/ref 解析为 GitHub 页面地址。
/// - 图片：经 [GhImage] 加载（相对路径解析到 raw.githubusercontent.com，并按设置走 gh-proxy）。
/// - 代码块：按语言高亮（re_highlight），支持 GitHub 扩展（任务列表、表格、删除线、脚注）。
class MarkdownView extends StatelessWidget {
  const MarkdownView({
    super.key,
    required this.data,
    this.selectable = false,
    this.owner,
    this.repo,
    this.ref,
  });

  final String data;
  final bool selectable;

  /// 用于解析相对链接与相对图片的仓库信息。
  final String? owner;
  final String? repo;

  /// 分支 / 标签 / 提交；为空时使用 HEAD。
  final String? ref;

  bool get _hasRepo {
    final owner = this.owner;
    final repo = this.repo;
    return owner != null && owner.isNotEmpty && repo != null && repo.isNotEmpty;
  }

  String get _encodedRef => Uri.encodeComponent(ref ?? 'HEAD');

  /// GitHub 上当前文档所在目录（默认仓库根目录）。
  Uri? get pageBase => _hasRepo
      ? Uri.https('github.com', '/$owner/$repo/blob/$_encodedRef/')
      : null;

  /// raw.githubusercontent.com 上当前文档所在目录。
  Uri? get rawBase => _hasRepo
      ? Uri.https('raw.githubusercontent.com', '/$owner/$repo/$_encodedRef/')
      : null;

  /// 把 Markdown 中的相对地址解析为绝对地址；绝对地址原样返回，
  /// 无 [base] 可用且为相对地址时返回 null。
  static String? resolveLink(String? href, Uri? base) {
    if (href == null || href.isEmpty) return null;
    final uri = Uri.tryParse(href);
    if (uri == null) return null;
    if (uri.hasScheme || href.startsWith('//')) return href;
    if (base == null) return null;
    return base.resolveUri(uri).toString();
  }

  /// 打开外链；平台通道不可用或系统拒绝时用横幅提示，不让异常冒泡。
  static Future<void> openLink(BuildContext context, String href) =>
      openExternalLink(context, href);

  @override
  Widget build(BuildContext context) {
    final styleSheet = buildMarkdownStyleSheet(context);
    final pageBase = this.pageBase;
    final rawBase = this.rawBase;
    // pre 与 code 必须共用同一个 builder 实例，才能在两者之间传递块级状态与语言。
    final codeBuilder = MarkdownCodeBuilder(
      padding: styleSheet.codeblockPadding ?? EdgeInsets.zero,
      codeStyle: styleSheet.code,
    );
    return MarkdownBody(
      data: data,
      selectable: selectable,
      styleSheet: styleSheet,
      extensionSet: md.ExtensionSet.gitHubFlavored,
      listItemCrossAxisAlignment: MarkdownListItemCrossAxisAlignment.start,
      onTapLink: (_, href, _) {
        final resolved = resolveLink(href, pageBase) ?? href;
        if (resolved != null && resolved.isNotEmpty) {
          unawaited(openLink(context, resolved));
        }
      },
      sizedImageBuilder: (config) {
        final uri = config.uri;
        // 内嵌的 base64 图片不走网络缓存，直接解码显示。
        if (uri.isScheme('data')) {
          final bytes = uri.data?.contentAsBytes();
          if (bytes != null) {
            return Image.memory(bytes, fit: BoxFit.fitWidth);
          }
        }
        final source = uri.toString();
        final resolved = resolveLink(source, rawBase) ?? source;
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: GhImage(url: resolved, fit: BoxFit.fitWidth),
        );
      },
      checkboxBuilder: (checked) => _TaskCheckbox(checked: checked),
      builders: <String, MarkdownElementBuilder>{
        'pre': codeBuilder,
        'code': codeBuilder,
      },
    );
  }
}

/// 任务列表复选框（只读展示，不可切换）。
class _TaskCheckbox extends StatelessWidget {
  const _TaskCheckbox({required this.checked});

  final bool checked;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 3),
      child: SizedBox.square(
        dimension: 14,
        child: DecoratedBox(
          decoration: ShapeDecoration(
            color: checked ? colorScheme.primary : Colors.transparent,
            shape: AppShape.all(3).copyWith(
              side: BorderSide(
                color: checked ? colorScheme.primary : colorScheme.outline,
              ),
            ),
          ),
          child: checked
              ? Center(
                  child: GlyphIcon(
                    Glyphs.check,
                    size: 10,
                    color: colorScheme.onPrimary,
                  ),
                )
              : null,
        ),
      ),
    );
  }
}
