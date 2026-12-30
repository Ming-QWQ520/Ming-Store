import 'package:ming_store/core/error/app_exception.dart';

/// 保护结果：替换为占位符后的文本 + 占位表（编号 → 原始片段）。
class ProtectedMarkdown {
  const ProtectedMarkdown({required this.text, required this.placeholders});

  final String text;

  /// 只读占位表，按编号升序。
  final Map<int, String> placeholders;
}

/// Markdown 结构保护器。
///
/// LLM 翻译最容易破坏的是链接地址、图片地址、代码与 HTML 标签；这些片段在翻译前
/// 被替换为 `⟦MSn⟧` 占位符，翻译后再原样放回。占位符只含大写字母、数字与罕见括号，
/// 不会与任何自然语言冲突，也便于校验模型是否完整保留。
class MarkdownProtector {
  /// 翻译结果无法安全还原时使用的用户提示。
  static const String corruptedMessage = '翻译结果损坏了 Markdown 结构，已回退为原文';

  /// 占位符的识别模式；允许模型在括号内多加空白，但不允许改动编号。
  static final RegExp placeholderPattern = RegExp('⟦\\s*MS(\\d+)\\s*⟧');

  static final RegExp _fenceLine = RegExp(r'^[ \t]{0,3}(`{3,}|~{3,})');
  // 行内代码可以跨行，但不能跨越空行，避免一个落单的反引号吞掉整篇文档。
  static final RegExp _inlineCode = RegExp(r'(`+)(?:(?!\n[ \t]*\n)[\s\S])*?\1');
  static final RegExp _image = RegExp(
    r'!\[([^\]]*)\]\(\s*(<[^>]*>|[^)\s]+)(?:\s+("[^"]*"|\x27[^\x27]*\x27|\([^)]*\)))?\s*\)',
  );
  static final RegExp _link = RegExp(
    r'\[([^\]]*)\]\(\s*(<[^>]*>|[^)\s]+)(?:\s+("[^"]*"|\x27[^\x27]*\x27|\([^)]*\)))?\s*\)',
  );
  // HTML 注释与标签整体保护，标签属性里可能带有地址、样式或图片链接。
  static final RegExp _html = RegExp(r'<!--[\s\S]*?-->|</?[A-Za-z][^<>]*>');
  static final RegExp _url = RegExp(
    r'\b(?:https?://|www\.)[^\s<>()\[\]"\x27\x60]+',
  );

  final Map<int, String> _table = <int, String>{};
  int _counter = 0;
  int _fenceCount = 0;

  /// 保护 [markdown] 中的不可翻译片段；不含 Markdown 的纯文本会原样通过。
  ProtectedMarkdown protect(String markdown) {
    _table.clear();
    _counter = 0;
    var text = markdown.replaceAll('\r\n', '\n');
    _fenceCount = _countFences(text);
    text = _protectFences(text);
    text = text.replaceAllMapped(_inlineCode, (m) => _placeholder(m[0]!));
    text = text.replaceAllMapped(_image, (m) => _placeholder(m[0]!));
    text = text.replaceAllMapped(_link, (m) {
      // 锚文本可翻译，只保护 `(url "title")` 这一部分；按原文切片以保证还原后逐字一致。
      // m[0] 形如 `[anchor](url "title")`，`[`、anchor、`]` 依次占 1 + len + 1 个字符。
      final destination = m[0]!.substring(2 + m[1]!.length);
      return '[${m[1]}]${_placeholder(destination)}';
    });
    text = text.replaceAllMapped(_html, (m) => _placeholder(m[0]!));
    text = text.replaceAllMapped(_url, (m) {
      final url = _trimTrailing(m[0]!);
      return '${_placeholder(url)}${m[0]!.substring(url.length)}';
    });
    return ProtectedMarkdown(
      text: text,
      placeholders: Map<int, String>.unmodifiable(_table),
    );
  }

  /// 把占位符替换回原始片段。
  ///
  /// 占位符被丢失、重复、篡改，或译文新增了代码围栏，都视为结构损坏并抛出
  /// [TranslationException]，由上层回退为原文。
  String restore(String text) {
    final seen = <int>{};
    final restored = text.replaceAllMapped(placeholderPattern, (m) {
      final id = int.parse(m.group(1)!);
      final original = _table[id];
      if (original == null || !seen.add(id)) {
        throw const TranslationException(userMessage: corruptedMessage);
      }
      return original;
    });
    if (seen.length != _table.length || _countFences(restored) != _fenceCount) {
      throw const TranslationException(userMessage: corruptedMessage);
    }
    return restored;
  }

  String _placeholder(String raw) {
    final id = _counter++;
    _table[id] = raw;
    return '⟦MS$id⟧';
  }

  /// 围栏代码块（``` 或 ~~~）从开围栏到匹配的闭围栏整体保护；未闭合时保护到文末。
  String _protectFences(String text) {
    final lines = text.split('\n');
    final output = <String>[];
    var i = 0;
    while (i < lines.length) {
      final opening = _fenceLine.firstMatch(lines[i]);
      if (opening == null) {
        output.add(lines[i]);
        i++;
        continue;
      }
      final fence = opening.group(1)!;
      var end = i + 1;
      while (end < lines.length && !_isClosingFence(lines[end], fence)) {
        end++;
      }
      if (end < lines.length) end++;
      output.add(_placeholder(lines.sublist(i, end).join('\n')));
      i = end;
    }
    return output.join('\n');
  }

  static bool _isClosingFence(String line, String fence) {
    final match = _fenceLine.firstMatch(line);
    if (match == null) return false;
    final closing = match.group(1)!;
    return closing.codeUnitAt(0) == fence.codeUnitAt(0) &&
        closing.length >= fence.length &&
        line.substring(match.end).trim().isEmpty;
  }

  static int _countFences(String text) {
    var count = 0;
    for (final line in text.split('\n')) {
      if (_fenceLine.hasMatch(line)) count++;
    }
    return count;
  }

  /// 去掉紧贴在裸链接末尾的标点（句子结尾的句号、逗号等不属于链接）。
  static String _trimTrailing(String url) {
    var end = url.length;
    while (end > 0 && '.,;:!?'.contains(url[end - 1])) {
      end--;
    }
    if (end > 0 && url[end - 1] == ')') {
      final body = url.substring(0, end);
      final opens = '('.allMatches(body).length;
      if (')'.allMatches(body).length > opens) end--;
    }
    return url.substring(0, end);
  }
}
