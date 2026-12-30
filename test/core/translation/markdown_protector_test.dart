import 'package:flutter_test/flutter_test.dart';
import 'package:ming_store/core/error/app_exception.dart';
import 'package:ming_store/core/translation/markdown_protector.dart';

/// 模拟 LLM：把不在占位符里的英文单词改成大写，占位符原样保留。
String fakeTranslate(String protected) {
  final buffer = StringBuffer();
  var i = 0;
  while (i < protected.length) {
    final start = protected.indexOf('⟦', i);
    if (start < 0) {
      buffer.write(protected.substring(i).toUpperCase());
      break;
    }
    final end = protected.indexOf('⟧', start);
    buffer.write(protected.substring(i, start).toUpperCase());
    buffer.write(protected.substring(start, end + 1));
    i = end + 1;
  }
  return buffer.toString();
}

void main() {
  late MarkdownProtector protector;

  setUp(() {
    protector = MarkdownProtector();
  });

  String roundTrip(String markdown) {
    final protected = protector.protect(markdown);
    return protector.restore(fakeTranslate(protected.text));
  }

  group('protect', () {
    test('纯文本不含 Markdown 时原样通过', () {
      final result = protector.protect('A simple description without markup. 2 < 3 & 4 > 1!');
      expect(result.text, 'A simple description without markup. 2 < 3 & 4 > 1!');
      expect(result.placeholders, isEmpty);
      expect(protector.restore(result.text), 'A simple description without markup. 2 < 3 & 4 > 1!');
    });

    test('占位符形如 ⟦MSn⟧ 且编号递增', () {
      final result = protector.protect('a `b` c `d` e');
      expect(result.text, 'a ⟦MS0⟧ c ⟦MS1⟧ e');
      expect(result.placeholders, <int, String>{0: '`b`', 1: '`d`'});
    });

    test('围栏代码块整体保护，含语言标注与内部反引号', () {
      const block = '```dart\nvoid main() {\n  print(`x`);\n}\n```';
      final result = protector.protect('before\n$block\nafter');
      expect(result.text, 'before\n⟦MS0⟧\nafter');
      expect(result.placeholders[0], block);
    });

    test('波浪线围栏与未闭合围栏', () {
      final tilde = protector.protect('x\n~~~\n[a](b)\n~~~\ny');
      expect(tilde.text, 'x\n⟦MS0⟧\ny');
      final unclosed = protector.protect('intro\n```\ncode with [link](http://x)\nstill code');
      expect(unclosed.text, 'intro\n⟦MS0⟧');
      expect(unclosed.placeholders[0], '```\ncode with [link](http://x)\nstill code');
      expect(protector.restore(unclosed.text), 'intro\n```\ncode with [link](http://x)\nstill code');
    });

    test('行内代码整体保护', () {
      final result = protector.protect('Use `print("<a>")` here and ``a ` b`` too.');
      expect(result.text, 'Use ⟦MS0⟧ here and ⟦MS1⟧ too.');
      expect(result.placeholders[0], '`print("<a>")`');
      expect(result.placeholders[1], '``a ` b``');
    });

    test('链接只保护 URL 与标题，锚文本可翻译', () {
      final result = protector.protect('See [the docs](https://example.com/a "Title") now');
      expect(result.text, 'See [the docs]⟦MS0⟧ now');
      expect(result.placeholders[0], '(https://example.com/a "Title")');
      expect(
        protector.restore('查看[文档]⟦MS0⟧'),
        '查看[文档](https://example.com/a "Title")',
      );
    });

    test('图片整体保护（含徽章）', () {
      final result = protector.protect('![Build Status](https://img.shields.io/badge/build-passing-green)');
      expect(result.text, '⟦MS0⟧');
      expect(
        result.placeholders[0],
        '![Build Status](https://img.shields.io/badge/build-passing-green)',
      );
    });

    test('链接包裹的徽章被拆成两个占位符', () {
      final result = protector.protect('[![stars](https://img.shields.io/x)](https://github.com/o/r)');
      expect(result.text, '[⟦MS0⟧]⟦MS1⟧');
      expect(result.placeholders[0], '![stars](https://img.shields.io/x)');
      expect(result.placeholders[1], '(https://github.com/o/r)');
      expect(protector.restore(result.text), '[![stars](https://img.shields.io/x)](https://github.com/o/r)');
    });

    test('HTML 标签与注释整体保护', () {
      final result = protector.protect(
        '<div align="center"><img src="https://x/y.png" alt="logo"></div>\n<!-- note -->\n<https://auto.link>',
      );
      expect(result.text, '⟦MS0⟧⟦MS1⟧⟦MS2⟧\n⟦MS3⟧\n⟦MS4⟧');
      expect(result.placeholders[1], '<img src="https://x/y.png" alt="logo">');
      expect(result.placeholders[3], '<!-- note -->');
      expect(result.placeholders[4], '<https://auto.link>');
    });

    test('裸 URL 被保护，句尾标点留在占位符之外', () {
      final result = protector.protect('Visit https://github.com/flutter/flutter. Now!');
      expect(result.text, 'Visit ⟦MS0⟧. Now!');
      expect(result.placeholders[0], 'https://github.com/flutter/flutter');
    });

    test('普通小于号比较不会被当作 HTML 标签', () {
      final result = protector.protect('if a < b and c > d then x <3 y');
      expect(result.placeholders, isEmpty);
    });

    test('Windows 换行会被统一为 LF', () {
      final result = protector.protect('line1\r\nline2');
      expect(result.text, 'line1\nline2');
    });
  });

  group('restore', () {
    test('翻译前后 Markdown 元素保持一致', () {
      const markdown = '# Title\n\n'
          'Some [text](https://example.com "t") and ![img](https://x/y.png).\n\n'
          '```sh\nnpm install\n```\n\n'
          '| a | b |\n|---|---|\n| `x` | y |\n\n'
          '<b>bold</b> https://bare.example.com\n';
      final restored = roundTrip(markdown);
      expect(restored, '# TITLE\n\n'
          'SOME [TEXT](https://example.com "t") AND ![img](https://x/y.png).\n\n'
          '```sh\nnpm install\n```\n\n'
          '| A | B |\n|---|---|\n| `x` | Y |\n\n'
          '<b>BOLD</b> https://bare.example.com\n');
    });

    test('占位符内多余空白被容忍', () {
      final result = protector.protect('[a](http://x)');
      expect(protector.restore('[b] ⟦ MS0 ⟧'), '[b] (http://x)');
    });

    test('占位符丢失时抛出异常', () {
      protector.protect('see [docs](http://x) and `code`');
      expect(
        () => protector.restore('查看文档与代码'),
        throwsA(
          isA<TranslationException>().having(
            (e) => e.userMessage,
            'userMessage',
            MarkdownProtector.corruptedMessage,
          ),
        ),
      );
    });

    test('占位符重复或编号被篡改时抛出异常', () {
      protector.protect('[a](http://x)');
      expect(() => protector.restore('⟦MS0⟧ ⟦MS0⟧'), throwsA(isA<TranslationException>()));
      expect(() => protector.restore('⟦MS1⟧'), throwsA(isA<TranslationException>()));
    });

    test('模型新增代码围栏导致奇偶不平衡时抛出异常', () {
      protector.protect('plain text');
      expect(
        () => protector.restore('plain text\n```\n'),
        throwsA(isA<TranslationException>()),
      );
      protector.protect('a\n```\ncode\n```\nb');
      expect(
        () => protector.restore('a\n```\ncode\n```\nb\n```\n'),
        throwsA(isA<TranslationException>()),
      );
    });

    test('模型删掉原有围栏时抛出异常', () {
      protector.protect('a\n```\ncode\n```\nb');
      expect(() => protector.restore('a\nb'), throwsA(isA<TranslationException>()));
    });

    test('还原结果逐字等于原文', () {
      const markdown = 'x [a](http://1) y ![b](http/2.png) `c` <i>d</i> http://3\n```\ne\n```';
      final result = protector.protect(markdown);
      expect(protector.restore(result.text), markdown);
    });
  });
}
