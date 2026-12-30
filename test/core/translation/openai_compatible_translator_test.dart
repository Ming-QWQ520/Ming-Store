import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ming_store/core/error/app_exception.dart';
import 'package:ming_store/core/network/logging_interceptor.dart';
import 'package:ming_store/core/translation/openai_compatible_translator.dart';
import 'package:ming_store/core/translation/translation_models.dart';

import '../fake_http_adapter.dart';

const _provider = TranslationProviderConfig(
  id: 'deepseek',
  name: 'DeepSeek',
  baseUrl: 'https://api.deepseek.com/chat/completions',
  apiKey: 'sk-test-key',
  model: 'deepseek-chat',
  extraHeaders: <String, String>{'X-Custom': 'yes'},
);

Map<String, Object?> _completion(String content) => <String, Object?>{
  'id': 'chatcmpl-1',
  'choices': <Object?>[
    <String, Object?>{
      'index': 0,
      'message': <String, Object?>{'role': 'assistant', 'content': content},
      'finish_reason': 'stop',
    },
  ],
};

void main() {
  late FakeHttpAdapter adapter;
  late OpenAiCompatibleTranslator translator;

  /// 创建被测对象；必须在测试给 [adapter] 赋值**之后**调用。
  ///
  /// Dio 只持有创建时传入的适配器实例，之后再给 `adapter` 变量重新赋值
  /// 不会影响已经创建好的 Dio，因此替换适配器后必须重新创建 translator。
  OpenAiCompatibleTranslator createTranslator() {
    final dio = Dio(BaseOptions(contentType: Headers.jsonContentType))
      ..httpClientAdapter = adapter
      ..interceptors.add(LoggingInterceptor(enabled: true, log: (_) {}));
    return OpenAiCompatibleTranslator(dio: dio);
  }

  setUp(() {
    adapter = FakeHttpAdapter.json(_completion('译文'));
    translator = createTranslator();
  });

  group('请求格式', () {
    test('POST 到供应商地址，携带鉴权 / JSON / 额外请求头', () async {
      await translator.translate(provider: _provider, text: 'hello', targetLanguage: 'zh');
      final request = adapter.requests.single;
      expect(request.method, 'POST');
      expect(request.uri.toString(), _provider.baseUrl);
      expect(request.headers['authorization'], 'Bearer sk-test-key');
      expect(request.headers['content-type'], Headers.jsonContentType);
      expect(request.headers['x-custom'], 'yes');
    });

    test('请求体包含模型、温度与 system / user 消息', () async {
      await translator.translate(provider: _provider, text: 'hello ⟦MS0⟧', targetLanguage: 'zh');
      final body = jsonDecode(adapter.bodies.single!) as Map<String, Object?>;
      expect(body['model'], 'deepseek-chat');
      expect(body['temperature'], 0.2);
      final messages = body['messages']! as List<Object?>;
      final system = messages[0]! as Map<String, Object?>;
      final user = messages[1]! as Map<String, Object?>;
      expect(system['role'], 'system');
      expect(system['content'], contains('简体中文'));
      expect(system['content'], contains('⟦MS0⟧'));
      expect(system['content'], contains('原样保留'));
      expect(user['role'], 'user');
      expect(user['content'], 'hello ⟦MS0⟧');
    });

    test('目标语言名称映射到系统提示', () {
      expect(OpenAiCompatibleTranslator.languageName('zh'), '简体中文');
      expect(OpenAiCompatibleTranslator.languageName('ZH-TW'), '繁體中文');
      expect(OpenAiCompatibleTranslator.languageName('en'), '英文');
      expect(OpenAiCompatibleTranslator.languageName('xx'), 'xx');
      expect(OpenAiCompatibleTranslator.systemPrompt('en'), contains('英文'));
    });

    test('片段不含占位符时系统提示不提占位符，避免模型凭空输出', () async {
      await translator.translate(provider: _provider, text: 'A plain description.', targetLanguage: 'zh');
      final body = jsonDecode(adapter.bodies.single!) as Map<String, Object?>;
      final messages = body['messages']! as List<Object?>;
      final system = (messages[0]! as Map<String, Object?>)['content']! as String;
      expect(system, isNot(contains('⟦')));
      expect(system, contains('原样保留'));
      expect(OpenAiCompatibleTranslator.systemPrompt('zh', placeholders: false), system);
    });

    test('响应按 responsePath 取值', () async {
      adapter = FakeHttpAdapter.json(<String, Object?>{
        'data': <String, Object?>{
          'items': <Object?>[
            <String, Object?>{'text': '路径命中'},
          ],
        },
      });
      translator = createTranslator();
      final result = await translator.translate(
        provider: _provider.copyWith(responsePath: 'data.items[0].text'),
        text: 'x',
        targetLanguage: 'zh',
      );
      expect(result, '路径命中');
    });

    test('响应去掉模型额外包裹的代码围栏与首尾空白', () async {
      adapter = FakeHttpAdapter.json(_completion('\n```\n干净的译文\n```\n'));
      translator = createTranslator();
      expect(
        await translator.translate(provider: _provider, text: 'x', targetLanguage: 'zh'),
        '干净的译文',
      );
    });
  });

  group('分块', () {
    test('短文本只请求一次并原样返回', () async {
      final result = await translator.translate(provider: _provider, text: 'short', targetLanguage: 'zh');
      expect(result, '译文');
      expect(adapter.requests, hasLength(1));
    });

    test('空文本不发起请求', () async {
      expect(await translator.translate(provider: _provider, text: '', targetLanguage: 'zh'), '');
      expect(adapter.requests, isEmpty);
    });

    test('相邻段落合并，超过上限按空行分块并用空行拼接', () async {
      final paragraphs = List<String>.generate(3, (i) => 'p$i ${'a' * 1990}');
      var call = 0;
      adapter = FakeHttpAdapter((_, _) {
        call++;
        return FakeHttpAdapter.jsonResponse(_completion('[$call]'));
      });
      translator = createTranslator();
      final result = await translator.translate(
        provider: _provider,
        text: paragraphs.join('\n\n'),
        targetLanguage: 'zh',
      );
      expect(result, '[1]\n\n[2]\n\n[3]');
      expect(adapter.requests, hasLength(3));
      expect(adapter.bodies, hasLength(3));
      for (final body in adapter.bodies) {
        final decoded = jsonDecode(body!) as Map<String, Object?>;
        final messages = decoded['messages']! as List<Object?>;
        final content = (messages[1]! as Map<String, Object?>)['content']! as String;
        expect(content.length, lessThanOrEqualTo(3000));
        expect(content, startsWith('p'));
      }
    });

    test('小段落会被打包到同一块', () {
      // 四段合并后是 a\n\nb\n\nc\n\nd，恰好 10 个字符，没有超过上限，应全部打进同一块。
      expect(
        splitTranslationChunks('a\n\nb\n\nc\n\nd', maxChars: 10),
        <String>['a\n\nb\n\nc\n\nd'],
      );
      // 再多一段会超出上限：保留已满的一块，从新段开始另起一块。
      expect(
        splitTranslationChunks('a\n\nb\n\nc\n\nd\n\ne', maxChars: 10),
        <String>['a\n\nb\n\nc\n\nd', 'e'],
      );
    });

    test('超长段落按行切分，单行超长按字符切分且不切断占位符', () {
      final chunks = splitTranslationChunks('x' * 3500, maxChars: 3000);
      expect(chunks, hasLength(2));
      expect(chunks.first.length, 3000);
      expect(chunks.join(), 'x' * 3500);

      const placeholder = '⟦MS12⟧';
      final line = 'y' * 2995 + placeholder + 'z' * 100;
      final pieces = splitTranslationChunks(line, maxChars: 3000);
      expect(pieces.any((piece) => piece.contains(placeholder)), isTrue);
      expect(pieces.every((piece) => piece.length <= 3000), isTrue);

      final lines = '${'a' * 1500}\n${'b' * 1500}\n${'c' * 1500}';
      expect(splitTranslationChunks(lines, maxChars: 3000), <String>[
        'a' * 1500,
        'b' * 1500,
        'c' * 1500,
      ]);
      expect(splitTranslationChunks('a' * 1500, maxChars: 3000), <String>['a' * 1500]);
    });

    test('硬切点落在占位符内部时退到占位符之前，拼接后与原文一致', () {
      const placeholder = '⟦MS12⟧';
      final line = 'abc$placeholder${'z' * 20}';
      final chunks = splitTranslationChunks(line, maxChars: 8);
      expect(chunks.join(), line);
      expect(chunks.first, 'abc');
      expect(chunks[1], '${placeholder}zz');
      expect(chunks.any((chunk) => chunk.contains(placeholder)), isTrue);
      expect(chunks.every((chunk) => chunk.length <= 8), isTrue);
    });

    test('占位符从段首开始且切点在其内部时整体后移，不切断', () {
      const placeholder = '⟦MS12⟧';
      final line = '$placeholder${'z' * 10}';
      final chunks = splitTranslationChunks(line, maxChars: 4);
      expect(chunks.join(), line);
      expect(chunks.first, placeholder);
      expect(chunks.any((chunk) => chunk.contains(placeholder)), isTrue);
    });

    test('单个分块失败则整体抛出异常', () async {
      adapter = FakeHttpAdapter.sequence(<FakeHandler>[
        FakeHttpAdapter.json(_completion('ok')).call,
        FakeHttpAdapter.json(
          const <String, Object?>{'error': <String, Object?>{'message': 'boom'}},
          statusCode: 500,
        ).call,
      ]);
      translator = createTranslator();
      await expectLater(
        translator.translate(
          provider: _provider,
          text: '${'a' * 2000}\n\n${'b' * 2000}',
          targetLanguage: 'zh',
        ),
        throwsA(isA<TranslationException>()),
      );
      expect(adapter.requests, hasLength(2));
    });
  });

  group('错误映射', () {
    test('401 / 403 → 检查 API Key', () async {
      adapter = FakeHttpAdapter.json(
        const <String, Object?>{'error': <String, Object?>{'message': 'Authentication Fails'}},
        statusCode: 401,
      );
      translator = createTranslator();
      await expectLater(
        translator.translate(provider: _provider, text: 'x', targetLanguage: 'zh'),
        throwsA(
          isA<TranslationException>()
              .having((e) => e.userMessage, 'userMessage', OpenAiCompatibleTranslator.rejectedMessage)
              .having((e) => e.providerId, 'providerId', 'deepseek'),
        ),
      );
      adapter = FakeHttpAdapter.json(const <String, Object?>{}, statusCode: 403);
      translator = createTranslator();
      await expectLater(
        translator.translate(provider: _provider, text: 'x', targetLanguage: 'zh'),
        throwsA(isA<TranslationException>()),
      );
    });

    test('其他非 2xx → TranslationException', () async {
      adapter = FakeHttpAdapter.json(
        const <String, Object?>{'error': <String, Object?>{'message': 'Server Error'}},
        statusCode: 503,
      );
      translator = createTranslator();
      await expectLater(
        translator.translate(provider: _provider, text: 'x', targetLanguage: 'zh'),
        throwsA(isA<TranslationException>()),
      );
    });

    test('429 → 请求过于频繁', () async {
      adapter = FakeHttpAdapter.json(const <String, Object?>{}, statusCode: 429);
      translator = createTranslator();
      await expectLater(
        translator.translate(provider: _provider, text: 'x', targetLanguage: 'zh'),
        throwsA(
          isA<TranslationException>().having(
            (e) => e.userMessage,
            'userMessage',
            OpenAiCompatibleTranslator.rateLimitedMessage,
          ),
        ),
      );
    });

    test('网络错误 → NetworkException', () async {
      adapter = FakeHttpAdapter(FakeHttpAdapter.connectionError());
      translator = createTranslator();
      await expectLater(
        translator.translate(provider: _provider, text: 'x', targetLanguage: 'zh'),
        throwsA(isA<NetworkException>()),
      );
    });

    test('超时 → RequestTimeoutException', () async {
      adapter = FakeHttpAdapter(FakeHttpAdapter.receiveTimeout());
      translator = createTranslator();
      await expectLater(
        translator.translate(provider: _provider, text: 'x', targetLanguage: 'zh'),
        throwsA(isA<RequestTimeoutException>()),
      );
    });

    test('响应路径取不到字符串 → 响应格式错误', () async {
      adapter = FakeHttpAdapter.json(_completion('x'));
      translator = createTranslator();
      await expectLater(
        translator.translate(
          provider: _provider.copyWith(responsePath: 'choices[0].message.content.missing'),
          text: 'x',
          targetLanguage: 'zh',
        ),
        throwsA(
          isA<TranslationException>().having(
            (e) => e.userMessage,
            'userMessage',
            OpenAiCompatibleTranslator.badResponseMessage,
          ),
        ),
      );
    });

    test('响应内容为空 → 空结果错误', () async {
      adapter = FakeHttpAdapter.json(_completion('   '));
      translator = createTranslator();
      await expectLater(
        translator.translate(provider: _provider, text: 'x', targetLanguage: 'zh'),
        throwsA(
          isA<TranslationException>().having(
            (e) => e.userMessage,
            'userMessage',
            OpenAiCompatibleTranslator.emptyResponseMessage,
          ),
        ),
      );
    });
  });
}
