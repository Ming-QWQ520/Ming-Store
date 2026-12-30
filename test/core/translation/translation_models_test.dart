import 'package:flutter_test/flutter_test.dart';
import 'package:ming_store/core/translation/response_path_resolver.dart';
import 'package:ming_store/core/translation/translation_models.dart';

void main() {
  group('TranslationProviderConfig', () {
    test('内置 DeepSeek 供应商默认未配置', () {
      final deepSeek = TranslationProviderConfig.deepSeek();
      expect(deepSeek.id, 'deepseek');
      expect(deepSeek.baseUrl, 'https://api.deepseek.com/chat/completions');
      expect(deepSeek.model, 'deepseek-chat');
      expect(deepSeek.apiKey, isEmpty);
      expect(deepSeek.isConfigured, isFalse);
      expect(deepSeek.responsePath, TranslationProviderConfig.defaultResponsePath);
    });

    test('isConfigured 要求地址、Key、模型都非空', () {
      final base = TranslationProviderConfig.deepSeek();
      expect(base.copyWith(apiKey: 'sk').isConfigured, isTrue);
      expect(base.copyWith(apiKey: ' ', baseUrl: '').isConfigured, isFalse);
      expect(base.copyWith(apiKey: 'sk', model: '').isConfigured, isFalse);
    });

    test('JSON 序列化往返一致', () {
      const config = TranslationProviderConfig(
        id: 'custom',
        name: '自定义',
        baseUrl: 'https://example.com/v1/chat/completions',
        apiKey: 'sk-abc',
        model: 'gpt-x',
        extraHeaders: <String, String>{'X-Title': 'Ming-Store'},
        responsePath: 'choices[0].message.content',
      );
      final restored = TranslationProviderConfig.fromJson(config.toJson());
      expect(restored, config);
      expect(restored.toJson(), config.toJson());
      expect(restored.extraHeaders, <String, String>{'X-Title': 'Ming-Store'});
    });

    test('字段缺失或类型不符时使用安全默认值', () {
      final config = TranslationProviderConfig.fromJson(const <String, Object?>{
        'id': 'x',
        'extraHeaders': <Object?, Object?>{'a': 1},
      });
      expect(config.name, isEmpty);
      expect(config.apiKey, isEmpty);
      expect(config.responsePath, TranslationProviderConfig.defaultResponsePath);
      expect(config.extraHeaders, <String, String>{'a': '1'});
      expect(TranslationProviderConfig.fromJson(const <String, Object?>{}).id, isEmpty);
      expect(
        TranslationProviderConfig.fromJson(const <String, Object?>{
          'extraHeaders': 'bad',
        }).extraHeaders,
        isEmpty,
      );
    });

    test('copyWith 只替换指定字段', () {
      final base = TranslationProviderConfig.deepSeek();
      final updated = base.copyWith(apiKey: 'k', model: 'm');
      expect(updated.id, base.id);
      expect(updated.name, base.name);
      expect(updated.apiKey, 'k');
      expect(updated.model, 'm');
    });
  });

  group('TranslationRequest', () {
    test('作为 family key：字段相同即相等', () {
      const a = TranslationRequest(text: 'hi', providerId: 'deepseek');
      const b = TranslationRequest(text: 'hi', providerId: 'deepseek');
      const c = TranslationRequest(text: 'hi', providerId: 'deepseek', targetLanguage: 'en');
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a == c, isFalse);
      expect(a.targetLanguage, 'zh');
      expect(a.toString(), isNot(contains('hi')));
    });
  });

  group('translationCacheKey', () {
    test('相同输入生成稳定的键', () {
      final first = translationCacheKey(
        text: '# Hello\n世界',
        targetLanguage: 'zh',
        providerId: 'deepseek',
        model: 'deepseek-chat',
      );
      final second = translationCacheKey(
        text: '# Hello\n世界',
        targetLanguage: 'zh',
        providerId: 'deepseek',
        model: 'deepseek-chat',
      );
      expect(first, second);
      expect(first, hasLength(64));
      expect(RegExp(r'^[0-9a-f]{64}$').hasMatch(first), isTrue);
    });

    test('原文、语言、供应商、模型任一变化都会生成新键', () {
      String key({
        String text = 't',
        String target = 'zh',
        String provider = 'p',
        String model = 'm',
      }) => translationCacheKey(
        text: text,
        targetLanguage: target,
        providerId: provider,
        model: model,
      );
      final base = key();
      expect(key(text: 't2'), isNot(base));
      expect(key(target: 'en'), isNot(base));
      expect(key(provider: 'p2'), isNot(base));
      expect(key(model: 'm2'), isNot(base));
      expect(key(text: 't '), isNot(base));
    });
  });

  group('resolveResponsePath', () {
    final data = <String, Object?>{
      'choices': <Object?>[
        <String, Object?>{
          'message': <String, Object?>{'content': 'hi'},
        },
      ],
      'list': <Object?>[
        <Object?>[1, 2],
        <Object?>[3],
      ],
      'text': 'plain',
    };

    test('支持点号与 [n] 组合', () {
      expect(resolveResponsePath(data, 'choices[0].message.content'), 'hi');
      expect(resolveResponsePath(data, 'list[1][0]'), 3);
      expect(resolveResponsePath(data, 'text'), 'plain');
      expect(resolveResponsePath(data, ' list [ 0 ] [ 1 ] '), 2);
      // 字段名与下标之间、相邻下标之间的空白都不影响取值。
      expect(resolveResponsePath(data, 'list[0] [1]'), 2);
      expect(resolveResponsePath(data, 'list [ 1 ] [ 0 ]'), 3);
      // 根为数组时路径可以直接以下标开头（没有字段名）。
      const rootList = <Object?>[
        <String, Object?>{'a': 1},
        <String, Object?>{'a': 2},
      ];
      expect(resolveResponsePath(rootList, '[1].a'), 2);
    });

    test('空路径返回原值', () {
      expect(resolveResponsePath(data, ''), same(data));
      expect(resolveResponsePath(data, '   '), same(data));
    });

    test('键不存在、下标越界、类型不符返回 null', () {
      expect(resolveResponsePath(data, 'choices[0].message.missing'), isNull);
      expect(resolveResponsePath(data, 'choices[5].message.content'), isNull);
      expect(resolveResponsePath(data, 'text.x'), isNull);
      expect(resolveResponsePath(data, 'choices.message.content'), isNull);
      expect(resolveResponsePath(null, 'a.b'), isNull);
    });

    test('语法不合法的路径返回 null', () {
      expect(resolveResponsePath(data, 'choices[0'), isNull);
      expect(resolveResponsePath(data, 'choices[-1].message'), isNull);
      expect(resolveResponsePath(data, 'choices..message'), isNull);
      expect(resolveResponsePath(data, 'choices[]'), isNull);
    });
  });
}
