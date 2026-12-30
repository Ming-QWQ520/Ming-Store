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

    test('链接地址含成对括号时整体保护，不留下裸露的右括号', () {
      final result = protector.protect('See [Wiki](https://en.wikipedia.org/wiki/Foo_(bar)) now');
      expect(result.text, 'See [Wiki]⟦MS0⟧ now');
      expect(result.placeholders[0], '(https://en.wikipedia.org/wiki/Foo_(bar))');
      expect(protector.restore('参见[维基]⟦MS0⟧'), '参见[维基](https://en.wikipedia.org/wiki/Foo_(bar))');

      final titled = protector.protect('a [t](https://x.com/p_(q)_(r) "title") b');
      expect(titled.placeholders[0], '(https://x.com/p_(q)_(r) "title")');
    });

    test('裸链接中的成对括号属于链接，包裹整个链接的括号不属于', () {
      final result = protector.protect('Go to https://x.com/a_(b) and (see https://y.com/c).');
      expect(result.text, 'Go to ⟦MS0⟧ and (see ⟦MS1⟧).');
      expect(result.placeholders, <int, String>{
        0: 'https://x.com/a_(b)',
        1: 'https://y.com/c',
      });
    });

    test('引用式链接定义、完整 / 折叠 / 快捷引用的引用键不被翻译', () {
      const markdown = '[GitHub]: https://github.com "GH"\n\n'
          'See [the site][github], [GitHub][], and [GitHub]. Also [note] stays.';
      final result = protector.protect(markdown);
      // 定义行整体保护；引用键大小写不敏感；未定义的 [note] 按普通文本处理。
      expect(result.text, '⟦MS0⟧\n\nSee [the site]⟦MS1⟧, ⟦MS2⟧, and ⟦MS3⟧. Also [note] stays.');
      expect(result.placeholders[0], '[GitHub]: https://github.com "GH"');
      expect(result.placeholders[1], '[github]');
      expect(result.placeholders[2], '[GitHub][]');
      expect(result.placeholders[3], '[GitHub]');
      expect(
        protector.restore('⟦MS0⟧\n\n参见[网站]⟦MS1⟧、⟦MS2⟧ 与 ⟦MS3⟧。另有 [备注]。'),
        '[GitHub]: https://github.com "GH"\n\n参见[网站][github]、[GitHub][] 与 [GitHub]。另有 [备注]。',
      );
    });

    test('占位符可以嵌套：图片 alt 含行内代码时逐层还原', () {
      const markdown = '![`x`](https://img.example.com/badge) and <b>`y`</b>';
      final result = protector.protect(markdown);
      expect(result.text, '⟦MS2⟧ and ⟦MS3⟧⟦MS1⟧⟦MS4⟧');
      expect(result.placeholders[2], '![⟦MS0⟧](https://img.example.com/badge)');
      expect(protector.restore(result.text), markdown);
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
      protector.protect('[a](http://x)');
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

    test('原文自带 ⟦MSn⟧ 字面量时不会与占位符冲突', () {
      const markdown = '```text\n⟦MS0⟧\n```\n\nOur tool uses ⟦MS0⟧ tokens and [docs](https://x.y).';
      final result = protector.protect(markdown);
      // 字面量按普通文本留给模型，生成的编号避开 0。
      expect(result.text, '⟦MS1⟧\n\nOur tool uses ⟦MS0⟧ tokens and [docs]⟦MS2⟧.');
      expect(result.placeholders.keys, isNot(contains(0)));
      expect(
        protector.restore('⟦MS1⟧\n\n我们的工具使用 ⟦MS0⟧ 标记与[文档]⟦MS2⟧。'),
        '```text\n⟦MS0⟧\n```\n\n我们的工具使用 ⟦MS0⟧ 标记与[文档](https://x.y)。',
      );
    });

    test('表格被删除或列数改变时抛出异常，仅调整对齐样式则通过', () {
      protector.protect('| a | b |\n|---|---|\n| 1 | 2 |');
      expect(
        () => protector.restore('- a: 1\n- b: 2'),
        throwsA(isA<TranslationException>()),
      );
      expect(
        () => protector.restore('| A | B |\n|---|---|---|\n| 1 | 2 |'),
        throwsA(isA<TranslationException>()),
      );
      expect(
        protector.restore('| A | B |\n| :--- | ---: |\n| 1 | 2 |'),
        '| A | B |\n| :--- | ---: |\n| 1 | 2 |',
      );
    });

    test('分隔线与代码块内的表格分隔行不计入表格校验', () {
      const markdown = '---\n\n```\n|---|---|\n```\n\n| only |\n|---|\n| 1 |';
      final result = protector.protect(markdown);
      expect(protector.restore(result.text), markdown);
      // 新增一个表格同样视为结构变化。
      expect(
        () => protector.restore('${result.text}\n\n| x |\n|---|'),
        throwsA(isA<TranslationException>()),
      );
    });

    test('编号溢出或指向不存在的占位符时抛出 TranslationException', () {
      protector.protect('plain');
      expect(
        () => protector.restore('⟦MS99999999999999999999⟧'),
        throwsA(
          isA<TranslationException>().having(
            (e) => e.userMessage,
            'userMessage',
            MarkdownProtector.corruptedMessage,
          ),
        ),
      );
      expect(() => protector.restore('⟦MS0⟧'), throwsA(isA<TranslationException>()));
    });

    test('模型输出使用 CRLF 时仍能通过结构校验', () {
      protector.protect('| a | b |\n|---|---|\n| 1 | 2 |');
      expect(
        protector.restore('| A | B |\r\n|---|---|\r\n| 1 | 2 |'),
        '| A | B |\n|---|---|\n| 1 | 2 |',
      );
    });
  });
}
