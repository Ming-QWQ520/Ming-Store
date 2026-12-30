import 'package:flutter/widgets.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:markdown/markdown.dart' as md;

import 'package:ming_store/shared/widgets/code_highlight.dart';

/// 同时接管 `pre` 与 `code`：代码块按语言高亮并横向滚动；行内代码保持默认渲染。
///
/// 需要同时注册 `pre`：flutter_markdown 只把块内文本交给已注册的块级 builder，
/// 且 `md.Element` 没有 parent 信息，只能靠 `pre` 的进入/离开来区分块级与行内代码。
class MarkdownCodeBuilder extends MarkdownElementBuilder {
  MarkdownCodeBuilder({
    required this.padding,
    required this.codeStyle,
  });

  final EdgeInsetsGeometry padding;
  final TextStyle? codeStyle;

  /// 代码块末尾由围栏换行产生，展示时去掉。
  static final RegExp _trailingNewline = RegExp(r'\n$');

  bool _inPre = false;
  String? _language;

  @override
  void visitElementBefore(md.Element element) {
    if (element.tag == 'pre') {
      _inPre = true;
      _language = null;
      return;
    }
    if (element.tag == 'code') {
      _language = languageOfClass(element.attributes['class']);
    }
  }

  @override
  Widget? visitText(md.Text text, TextStyle? preferredStyle) {
    if (!_inPre) return null;
    return CodeBlock(
      code: text.text.replaceFirst(_trailingNewline, ''),
      language: _language,
      padding: padding,
      textStyle: codeStyle ?? preferredStyle,
    );
  }

  @override
  Widget? visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    if (element.tag == 'pre') {
      _inPre = false;
    }
    return null;
  }
}
