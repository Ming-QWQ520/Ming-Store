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

  /// 链接 / 图片目标地址：尖括号包裹，或不含空白且括号成对（维基百科等地址本身带括号）。
  static const String _destination = r'(?:<[^>]*>|(?:[^)\s(]|\([^)\s()]*\))+)';
  static const String _title = r'("[^"]*"|\x27[^\x27]*\x27|\([^)]*\))';

  static final RegExp _fenceLine = RegExp(r'^[ \t]{0,3}(`{3,}|~{3,})');
  // 行内代码可以跨行，但不能跨越空行，避免一个落单的反引号吞掉整篇文档。
  static final RegExp _inlineCode = RegExp(r'(`+)(?:(?!\n[ \t]*\n)[\s\S])*?\1');
  static final RegExp _image = RegExp(
    '!\\[([^\\]]*)\\]\\(\\s*$_destination(?:\\s+$_title)?\\s*\\)',
  );
  static final RegExp _link = RegExp(
    '\\[([^\\]]*)\\]\\(\\s*$_destination(?:\\s+$_title)?\\s*\\)',
  );
  // 引用式链接定义（`[label]: url "title"`）独占一行；标签是引用键，不能被翻译。
  static final RegExp _referenceDefinition = RegExp(
    '^[ \\t]{0,3}\\[([^\\]\\n]+)\\]:[ \\t]*$_destination'
    '(?:[ \\t]+$_title)?[ \\t]*\$',
    multiLine: true,
  );
  // 完整引用 `[text][label]` 与折叠引用 `[text][]`。
  static final RegExp _fullReference = RegExp(r'\[([^\]]*)\]\[([^\]]*)\]');
  // 快捷引用 `[label]`：后面紧跟 `(` 或 `[` 的是内联链接 / 完整引用，不是快捷引用。
  static final RegExp _shortcutReference = RegExp(r'\[([^\]\n]+)\](?![ \t]*[(\[])');
  // HTML 注释与标签整体保护，标签属性里可能带有地址、样式或图片链接。
  static final RegExp _html = RegExp(r'<!--[\s\S]*?-->|</?[A-Za-z][^<>]*>');
  static final RegExp _url = RegExp(
    r'\b(?:https?://|www\.)(?:[^\s<>()\[\]"\x27\x60]|\([^()\s]*\))+',
  );
  // 表格分隔行（如 `|---|---:|`）；必须含竖线，以排除 `---` 这类分隔线。
  static final RegExp _tableDelimiter = RegExp(
    r'^[ \t]{0,3}\|?(?:[ \t]*:?-+:?[ \t]*\|)*[ \t]*:?-+:?[ \t]*\|?[ \t]*$',
  );
  static final RegExp _whitespace = RegExp(r'\s+');

  final Map<int, String> _table = <int, String>{};

  /// 原文中本来就和占位符同形的字面量编号（如介绍本工具的文档里的 `⟦MS0⟧`）。
  /// 生成的编号会避开它们，还原时这些编号按普通文本保留。
  final Set<int> _literalIds = <int>{};

  /// 全文中已定义的引用键（规范化后），用于识别快捷 / 折叠引用。
  final Set<String> _labels = <String>{};

  /// 原文中每个表格分隔行的列数，按出现顺序排列。
  List<int> _tableShape = const <int>[];
  int _counter = 0;
  int _fenceCount = 0;

  /// 保护 [markdown] 中的不可翻译片段；不含 Markdown 的纯文本会原样通过。
  ProtectedMarkdown protect(String markdown) {
    _table.clear();
    _literalIds.clear();
    _labels.clear();
    _counter = 0;
    var text = markdown.replaceAll('\r\n', '\n');
    _literalIds.addAll(_literalIdsIn(text));
    final lines = text.split('\n');
    final fences = _fenceSpans(lines);
    _fenceCount = _countFences(lines);
    _tableShape = _tableColumns(lines, fences);
    text = _replaceFences(lines, fences);
    text = _protectReferenceDefinitions(text);
    text = text.replaceAllMapped(_inlineCode, (m) => _placeholder(m[0]!));
    text = text.replaceAllMapped(_image, (m) => _placeholder(m[0]!));
    text = text.replaceAllMapped(_link, (m) {
      // 锚文本可翻译，只保护 `(url "title")` 这一部分；按原文切片以保证还原后逐字一致。
      // m[0] 形如 `[anchor](url "title")`，`[`、anchor、`]` 依次占 1 + len + 1 个字符。
      final destination = m[0]!.substring(2 + m[1]!.length);
      return '[${m[1]}]${_placeholder(destination)}';
    });
    text = _protectReferences(text);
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
  /// 占位符被丢失、重复、篡改，译文新增或删除了代码围栏，或者表格的数量 / 列数
  /// 发生变化，都视为结构损坏并抛出 [TranslationException]，由上层回退为原文。
  String restore(String text) {
    final seen = <int>{};
    var restored = text.replaceAll('\r\n', '\n');
    // 占位符可以嵌套（例如图片 alt 里的行内代码），外层展开后会露出内层，需逐层展开。
    while (true) {
      final expanded = restored.replaceAllMapped(placeholderPattern, (m) {
        final id = int.tryParse(m.group(1)!);
        if (id == null) throw _corrupted();
        final original = _table[id];
        if (original == null) {
          // 原文自带的 ⟦MSn⟧ 字面量不是占位符，按普通文本原样保留。
          if (_literalIds.contains(id)) return m[0]!;
          throw _corrupted();
        }
        if (!seen.add(id)) throw _corrupted();
        return original;
      });
      if (expanded == restored) break;
      restored = expanded;
    }
    if (seen.length != _table.length) throw _corrupted();
    final lines = restored.split('\n');
    final shape = _tableColumns(lines, _fenceSpans(lines));
    if (_countFences(lines) != _fenceCount || !_sameColumns(shape)) {
      throw _corrupted();
    }
    return restored;
  }

  static TranslationException _corrupted() =>
      const TranslationException(userMessage: corruptedMessage);

  bool _sameColumns(List<int> shape) {
    if (shape.length != _tableShape.length) return false;
    for (var i = 0; i < shape.length; i++) {
      if (shape[i] != _tableShape[i]) return false;
    }
    return true;
  }

  static Set<int> _literalIdsIn(String text) {
    final ids = <int>{};
    for (final match in placeholderPattern.allMatches(text)) {
      final id = int.tryParse(match.group(1)!);
      if (id != null) ids.add(id);
    }
    return ids;
  }

  String _placeholder(String raw) {
    while (_literalIds.contains(_counter)) {
      _counter++;
    }
    final id = _counter++;
    _table[id] = raw;
    return '⟦MS$id⟧';
  }

  String _protectReferenceDefinitions(String text) =>
      text.replaceAllMapped(_referenceDefinition, (m) {
        _labels.add(_normalizeLabel(m[1]!));
        return _placeholder(m[0]!);
      });

  /// 引用键是标识符，不能翻译；折叠引用的键就是锚文本，因此只能整体保护。
  String _protectReferences(String text) {
    final full = text.replaceAllMapped(_fullReference, (m) {
      final collapsed = m[2]!.isEmpty;
      final label = collapsed ? m[1]! : m[2]!;
      if (!_labels.contains(_normalizeLabel(label))) return m[0]!;
      return collapsed
          ? _placeholder(m[0]!)
          : '[${m[1]}]${_placeholder('[${m[2]}]')}';
    });
    return full.replaceAllMapped(_shortcutReference, (m) {
      final label = m[1]!;
      return _labels.contains(_normalizeLabel(label))
          ? _placeholder(m[0]!)
          : m[0]!;
    });
  }

  /// 与 CommonMark 一致：引用键忽略大小差异，连续空白视为一个空格。
  static String _normalizeLabel(String label) =>
      label.trim().replaceAll(_whitespace, ' ').toLowerCase();

  /// 围栏代码块（``` 或 ~~~）覆盖的行区间 `[start, end)`；未闭合时延伸到文末。
  static List<(int, int)> _fenceSpans(List<String> lines) {
    final spans = <(int, int)>[];
    var i = 0;
    while (i < lines.length) {
      final opening = _fenceLine.firstMatch(lines[i]);
      if (opening == null) {
        i++;
        continue;
      }
      final fence = opening.group(1)!;
      var end = i + 1;
      while (end < lines.length && !_isClosingFence(lines[end], fence)) {
        end++;
      }
      if (end < lines.length) end++;
      spans.add((i, end));
      i = end;
    }
    return spans;
  }

  /// 把每个围栏区间整体替换为一个占位符（区间内可能还有落单的围栏行，一并保留）。
  String _replaceFences(List<String> lines, List<(int, int)> spans) {
    final output = <String>[];
    var cursor = 0;
    for (final (start, end) in spans) {
      output.addAll(lines.sublist(cursor, start));
      output.add(_placeholder(lines.sublist(start, end).join('\n')));
      cursor = end;
    }
    output.addAll(lines.sublist(cursor));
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

  static int _countFences(List<String> lines) {
    var count = 0;
    for (final line in lines) {
      if (_fenceLine.hasMatch(line)) count++;
    }
    return count;
  }

  /// 围栏之外的表格分隔行及其列数；译文的对应列表必须与原文完全一致。
  static List<int> _tableColumns(List<String> lines, List<(int, int)> fences) {
    final columns = <int>[];
    var fence = 0;
    for (var i = 0; i < lines.length; i++) {
      while (fence < fences.length && i >= fences[fence].$2) {
        fence++;
      }
      if (fence < fences.length && i >= fences[fence].$1) continue;
      final line = lines[i];
      if (line.contains('|') && _tableDelimiter.hasMatch(line)) {
        columns.add(_columnCount(line));
      }
    }
    return columns;
  }

  static int _columnCount(String line) {
    var body = line.trim();
    if (body.startsWith('|')) body = body.substring(1);
    if (body.endsWith('|')) body = body.substring(0, body.length - 1);
    return body.split('|').length;
  }

  /// 去掉紧贴在裸链接末尾的标点（句子结尾的句号、逗号等不属于链接）。
  static String _trimTrailing(String url) {
    var end = url.length;
    while (end > 0 && '.,;:!?'.contains(url[end - 1])) {
      end--;
    }
    return url.substring(0, end);
  }
}
