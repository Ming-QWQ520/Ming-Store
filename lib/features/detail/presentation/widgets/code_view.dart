import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

import 'package:ming_store/shared/widgets/code_highlight.dart';

/// 扩展名 → re_highlight 语言标识。
const Map<String, String> _extensionLanguages = <String, String>{
  'dart': 'dart',
  'kt': 'kotlin',
  'kts': 'kotlin',
  'py': 'python',
  'rs': 'rust',
  'ts': 'typescript',
  'tsx': 'typescript',
  'js': 'javascript',
  'jsx': 'javascript',
  'mjs': 'javascript',
  'go': 'go',
  'cpp': 'cpp',
  'cc': 'cpp',
  'cxx': 'cpp',
  'hpp': 'cpp',
  'hh': 'cpp',
  'c': 'c',
  'h': 'c',
  'cs': 'csharp',
  'java': 'java',
  'swift': 'swift',
  'm': 'objectivec',
  'mm': 'objectivec',
  'rb': 'ruby',
  'php': 'php',
  'lua': 'lua',
  'scala': 'scala',
  'hs': 'haskell',
  'sh': 'bash',
  'bash': 'bash',
  'zsh': 'shell',
  'json': 'json',
  'yaml': 'yaml',
  'yml': 'yaml',
  'xml': 'xml',
  'html': 'xml',
  'htm': 'xml',
  'svg': 'xml',
  'css': 'css',
  'scss': 'scss',
  'less': 'less',
  'sql': 'sql',
  'md': 'markdown',
  'markdown': 'markdown',
  'gradle': 'gradle',
  'ini': 'ini',
  'toml': 'ini',
  'properties': 'properties',
  'dockerfile': 'dockerfile',
  'makefile': 'makefile',
  'mk': 'makefile',
  'cmake': 'cmake',
  'diff': 'diff',
  'patch': 'diff',
};

/// 没有扩展名但语言明确的文件名。
const Map<String, String> _fileNameLanguages = <String, String>{
  'dockerfile': 'dockerfile',
  'makefile': 'makefile',
  'cmakelists.txt': 'cmake',
  'rakefile': 'ruby',
  'gemfile': 'ruby',
  'podfile': 'ruby',
  'brewfile': 'ruby',
  '.gitignore': 'ini',
  '.editorconfig': 'ini',
  '.gitattributes': 'ini',
};

/// 根据文件名推断高亮语言；无法推断时返回 null（按纯文本显示）。
String? highlightLanguageFor(String fileName) {
  final lower = fileName.toLowerCase();
  final dot = lower.lastIndexOf('.');
  final byName = _fileNameLanguages[lower];
  if (byName != null) {
    return byName;
  }
  if (dot < 0 || dot == lower.length - 1) {
    return null;
  }
  return _extensionLanguages[lower.substring(dot + 1)];
}

/// 文件预览大小上限：超过则不做语法高亮，避免卡顿。
const int codeHighlightLimit = 200 * 1024;

/// 代码文本：按语言做语法高亮，颜色取自主题；未知语言或高亮失败时显示纯文本。
///
/// 高亮引擎与配色复用共享的 [highlightCode] / [syntaxThemeOf]，与 README 代码块保持一致。
class CodeView extends StatelessWidget {
  const CodeView({super.key, required this.code, this.language});

  final String code;

  /// re_highlight 语言标识（见 [highlightLanguageFor]）；为 null 或未注册时显示纯文本。
  final String? language;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final base = AppTextStyle.footnote.of(context).copyWith(
      fontFamily: 'monospace',
      color: colorScheme.onSurface,
      height: 1.45,
    );
    final span = code.length > codeHighlightLimit
        ? null
        : highlightCode(
            code: code,
            language: language,
            baseStyle: base,
            theme: syntaxThemeOf(colorScheme),
          );
    return Text.rich(
      span ?? TextSpan(text: code, style: base),
      softWrap: true,
    );
  }
}
