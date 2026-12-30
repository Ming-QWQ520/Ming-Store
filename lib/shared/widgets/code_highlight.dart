import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:re_highlight/languages/all.dart' show builtinAllLanguages;
import 'package:re_highlight/re_highlight.dart';

/// 全局复用的高亮引擎：按需注册全部内置语言（首次使用时初始化）。
final Highlight _highlighter = Highlight()..registerLanguages(builtinAllLanguages);

/// Markdown 代码块语言标识到 re_highlight 语言名的常见别名。
const Map<String, String> _languageAliases = <String, String>{
  'c++': 'cpp',
  'c#': 'csharp',
  'objective-c': 'objectivec',
  'shell': 'bash',
  'sh': 'bash',
  'zsh': 'bash',
  'console': 'bash',
  'yml': 'yaml',
  'gyp': 'python',
  'dockerfile': 'dockerfile',
  'makefile': 'makefile',
  'md': 'markdown',
  'text': 'plaintext',
  'txt': 'plaintext',
  'plain': 'plaintext',
};

/// 把 ``` 后的语言标识归一化为 re_highlight 可识别的名字；无法识别返回 null。
String? normalizeLanguage(String? raw) {
  if (raw == null) return null;
  var name = raw.trim().toLowerCase();
  if (name.isEmpty) return null;
  name = _languageAliases[name] ?? name;
  return _highlighter.getLanguage(name) == null ? null : name;
}

/// 从 `class="language-xxx"` 中取出语言标识。
String? languageOfClass(String? className) {
  if (className == null) return null;
  for (final token in className.split(RegExp(r'\s+'))) {
    if (token.startsWith('language-')) return token.substring(9);
  }
  return null;
}

/// 按主题色派生各语法作用域的样式，保证高亮随种子色与明暗模式变化。
Map<String, TextStyle> syntaxThemeOf(ColorScheme colorScheme) {
  final keyword = TextStyle(color: colorScheme.primary, fontWeight: FontWeight.w600);
  final type = TextStyle(color: colorScheme.secondary);
  final literal = TextStyle(color: colorScheme.tertiary);
  final string = TextStyle(color: colorScheme.success);
  final comment = TextStyle(color: colorScheme.onSurfaceVariant.opacity60, fontStyle: FontStyle.italic);
  final meta = TextStyle(color: colorScheme.onSurfaceVariant);
  return <String, TextStyle>{
    'keyword': keyword,
    'keyword.control': keyword,
    'keyword.operator': keyword,
    'keyword.type': type,
    'built_in': type,
    'type': type,
    'class': type,
    'title': type,
    'title.class_': type,
    'title.class_.inherited__': type,
    'title.function_': type,
    'function': type,
    'name': type,
    'selector-tag': type,
    'section': type,
    'literal': literal,
    'number': literal,
    'symbol': literal,
    'regexp': string,
    'string': string,
    'quote': string,
    'meta.string': string,
    'addition': string,
    'attr': meta,
    'attribute': meta,
    'variable': meta,
    'params': meta,
    'property': meta,
    'selector-class': meta,
    'selector-id': meta,
    'selector-attr': meta,
    'selector-pseudo': meta,
    'tag': meta,
    'meta': meta,
    'meta.keyword': meta,
    'comment': comment,
    'doctag': comment,
    'formula': comment,
    'code': comment,
    'deletion': TextStyle(color: colorScheme.error),
    'emphasis': const TextStyle(fontStyle: FontStyle.italic),
    'strong': const TextStyle(fontWeight: FontWeight.w600),
  };
}

/// 对代码做语法高亮，返回富文本片段；未知语言或出错时返回 null（按纯文本显示）。
TextSpan? highlightCode({
  required String code,
  required String? language,
  required TextStyle baseStyle,
  required Map<String, TextStyle> theme,
}) {
  final name = normalizeLanguage(language);
  if (name == null) return null;
  try {
    final result = _highlighter.highlight(code: code, language: name);
    final renderer = TextSpanRenderer(baseStyle, theme);
    result.render(renderer);
    return renderer.span;
  } on Error catch (error, stackTrace) {
    // 高亮失败只影响配色，不应影响整篇 README 的渲染。
    debugPrint('代码高亮失败（$name）: $error\n$stackTrace');
    return null;
  }
}

/// 代码块：横向可滚动、按语言高亮的等宽文本。
class CodeBlock extends StatelessWidget {
  const CodeBlock({
    super.key,
    required this.code,
    required this.language,
    required this.padding,
    this.textStyle,
  });

  final String code;
  final String? language;
  final EdgeInsetsGeometry padding;
  final TextStyle? textStyle;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final base = (textStyle ?? AppTextStyle.subheadline.of(context)).copyWith(
      fontFamily: 'monospace',
      fontSize: 13.5,
      height: 20 / 13.5,
      letterSpacing: 0,
      color: colorScheme.onSurface,
    );
    final spans = highlightCode(
      code: code,
      language: language,
      baseStyle: base,
      theme: syntaxThemeOf(colorScheme),
    );
    return Padding(
      padding: padding,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        primary: false,
        child: Text.rich(
          TextSpan(
            style: base,
            children: spans == null ? null : <InlineSpan>[spans],
            text: spans == null ? code : null,
          ),
          softWrap: false,
        ),
      ),
    );
  }
}
