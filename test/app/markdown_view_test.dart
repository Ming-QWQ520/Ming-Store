import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ming_store/shared/widgets/code_highlight.dart';
import 'package:ming_store/shared/widgets/gh_image.dart';
import 'package:ming_store/shared/widgets/markdown_view.dart';
import 'package:prism_ui/prism_ui.dart';

import '../helpers/test_app.dart';

const _markdown = '''
# Title

Some **bold** and *italic* text with `inline code`.

```dart
void main() {
  print('hi');
}
```

- [x] done task
- [ ] pending task

| a | b |
| - | - |
| 1 | 2 |

~~removed~~

[relative link](docs/guide.md)

[absolute link](https://flutter.dev)

![logo](assets/logo.png)
''';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    // url_launcher 的平台通道：记录被打开的链接并返回成功。
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/url_launcher'),
          (call) async {
            if (call.method == 'canLaunch' || call.method == 'launch') {
              return true;
            }
            return null;
          },
        );
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/url_launcher'),
          null,
        );
  });

  Future<void> pumpMarkdown(
    WidgetTester tester, {
    String data = _markdown,
    String? owner = 'o',
    String? repo = 'r',
    String? ref,
  }) async {
    usePhoneWindowSize(tester);
    await tester.pumpWidget(
      await buildTestApp(
        child: Surface(
          child: SingleChildScrollView(
            child: MarkdownView(data: data, owner: owner, repo: repo, ref: ref),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  test('相对链接按 owner/repo/ref 解析，绝对链接原样返回', () {
    expect(
      MarkdownView.resolveLink('docs/guide.md', Uri.parse('https://github.com/o/r/blob/HEAD/')),
      'https://github.com/o/r/blob/HEAD/docs/guide.md',
    );
    expect(
      MarkdownView.resolveLink('#section', Uri.parse('https://github.com/o/r/blob/dev/')),
      'https://github.com/o/r/blob/dev/#section',
    );
    // 按 RFC 3986 解析：`..` 只回退一级（去掉 base 路径的最后一段 `HEAD/`），
    // 因此落在仓库目录 o/r 下；期望值 `.../com/up.png` 需要回退三级才成立。
    expect(
      MarkdownView.resolveLink('../up.png', Uri.parse('https://raw.githubusercontent.com/o/r/HEAD/')),
      'https://raw.githubusercontent.com/o/r/up.png',
    );
    expect(MarkdownView.resolveLink('https://flutter.dev', null), 'https://flutter.dev');
    expect(MarkdownView.resolveLink('mailto:a@b.c', null), 'mailto:a@b.c');
    expect(MarkdownView.resolveLink('relative', null), isNull);
    expect(MarkdownView.resolveLink('', null), isNull);
    expect(MarkdownView.resolveLink(null, null), isNull);
  });

  testWidgets('标题、段落、代码块、任务列表与表格均能渲染', (tester) async {
    await pumpMarkdown(tester);

    expect(find.byType(MarkdownBody), findsOneWidget);
    expect(find.text('Title'), findsOneWidget);
    expect(find.textContaining('bold'), findsOneWidget);
    expect(find.byType(CodeBlock), findsOneWidget);
    expect(find.textContaining("print('hi');"), findsOneWidget);
    expect(find.text('done task'), findsOneWidget);
    expect(find.text('pending task'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('removed'), findsOneWidget);
    expect(find.byType(GhImage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('相对图片解析到 raw.githubusercontent.com', (tester) async {
    await pumpMarkdown(tester, ref: 'dev');
    final image = tester.widget<GhImage>(find.byType(GhImage));
    expect(image.url, 'https://raw.githubusercontent.com/o/r/dev/assets/logo.png');
  });

  testWidgets('点击链接会请求在外部浏览器打开（相对链接被解析）', (tester) async {
    final opened = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/url_launcher'),
          (call) async {
            if (call.method == 'launch') {
              opened.add((call.arguments as Map<Object?, Object?>)['url'] as String);
            }
            return true;
          },
        );
    await pumpMarkdown(tester, ref: 'main');

    await tester.tap(find.text('relative link'));
    await tester.pumpAndSettle();
    expect(
      opened,
      contains('https://github.com/o/r/blob/main/docs/guide.md'),
    );

    await tester.tap(find.text('absolute link'));
    await tester.pumpAndSettle();
    expect(opened, contains('https://flutter.dev'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('缺少仓库信息时点击相对链接不崩溃', (tester) async {
    await pumpMarkdown(tester, owner: null, repo: null);
    await tester.tap(find.text('relative link'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  test('语言别名归一化与代码高亮', () {
    expect(normalizeLanguage('Dart'), 'dart');
    expect(normalizeLanguage('C++'), 'cpp');
    expect(normalizeLanguage('yml'), 'yaml');
    expect(normalizeLanguage(''), isNull);
    expect(normalizeLanguage(null), isNull);
    expect(normalizeLanguage('no-such-lang'), isNull);
    expect(languageOfClass('language-dart foo'), 'dart');
    expect(languageOfClass('foo'), isNull);
    expect(languageOfClass(null), isNull);

    final base = const TextStyle(fontFamily: 'monospace', color: Color(0xFF000000));
    final theme = syntaxThemeOf(
      seededColorScheme(seedColor: const Color(0xFF2F6FED), brightness: Brightness.light),
    );
    final span = highlightCode(
      code: "void main() { print('hi'); }",
      language: 'dart',
      baseStyle: base,
      theme: theme,
    );
    expect(span, isNotNull);
    expect(span!.toPlainText(), "void main() { print('hi'); }");
    // 关键字与字符串应被着上不同颜色。
    expect(span.children, isNotEmpty);
    final colors = <Color?>{};
    span.visitChildren((child) {
      if (child is TextSpan && child.style?.color != null) colors.add(child.style!.color);
      return true;
    });
    expect(colors.length, greaterThan(1));
    expect(
      highlightCode(code: 'x', language: 'no-such-lang', baseStyle: base, theme: theme),
      isNull,
    );
  });
}
