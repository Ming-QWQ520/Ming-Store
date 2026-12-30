import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ming_store/core/database/app_database.dart';
import 'package:ming_store/core/database/translation_cache_dao.dart';
import 'package:ming_store/core/database/translation_providers_dao.dart';
import 'package:ming_store/core/error/app_exception.dart';
import 'package:ming_store/core/providers/database_provider.dart';
import 'package:ming_store/core/translation/translation_models.dart';
import 'package:ming_store/core/translation/translation_provider.dart';
import 'package:ming_store/core/translation/translation_providers_notifier.dart';
import 'package:ming_store/core/translation/translation_service_provider.dart';
import 'package:sqflite_common_ffi/sqflite_common_ffi.dart';

const _configured = TranslationProviderConfig(
  id: 'fake',
  name: 'Fake',
  baseUrl: 'https://fake.example.com/chat/completions',
  apiKey: 'sk-fake',
  model: 'fake-model',
);

/// 把非占位符文本转成大写的伪翻译服务，并统计调用次数。
class _CountingService extends TranslationService {
  int calls = 0;

  @override
  Future<String> translate({
    required TranslationProviderConfig provider,
    required String text,
    required String targetLanguage,
  }) async {
    calls++;
    return text.toUpperCase();
  }
}

class _FailingService extends TranslationService {
  @override
  Future<String> translate({
    required TranslationProviderConfig provider,
    required String text,
    required String targetLanguage,
  }) async {
    throw const TranslationException(userMessage: '翻译供应商不可用');
  }
}

void main() {
  late AppDatabase database;
  late ProviderContainer container;
  late _CountingService service;

  ProviderContainer createContainer({
    required TranslationService Function() service,
    List<TranslationProviderConfig> providers = const <TranslationProviderConfig>[_configured],
    bool overrideProviders = true,
  }) => ProviderContainer(
    retry: (retryCount, error) => null,
    overrides: [
      appDatabaseProvider.overrideWith((ref) => database),
      translationServiceProvider.overrideWith((ref) => service()),
      if (overrideProviders)
        translationProvidersProvider.overrideWithBuild((ref, notifier) => providers),
    ],
  );

  // 翻译缓存走 sqflite；宿主机上没有平台插件，必须切换到 ffi 实现才能打开内存库，
  // 否则打开数据库会抛异常并被 guardStorage 包装成 StorageException。
  setUpAll(sqfliteFfiInit);

  setUp(() {
    databaseFactory = databaseFactoryFfi;
    database = AppDatabase.memory();
    service = _CountingService();
    container = createContainer(service: () => service);
  });

  tearDown(() async {
    container.dispose();
    await database.close();
  });

  group('translationProvider', () {
    test('翻译时保护 Markdown 结构，还原后链接 / 代码保持不变', () async {
      const request = TranslationRequest(
        text: 'See [docs](https://example.com "t") and `code` now.',
        providerId: 'fake',
      );
      final result = await container.read(translationProvider(request).future);
      expect(result, 'SEE [DOCS](https://example.com "t") AND `code` NOW.');
      expect(service.calls, 1);
    });

    test('缓存命中后不再请求翻译服务', () async {
      const request = TranslationRequest(text: 'hello world', providerId: 'fake');
      expect(await container.read(translationProvider(request).future), 'HELLO WORLD');
      container.invalidate(translationProvider(request));
      expect(await container.read(translationProvider(request).future), 'HELLO WORLD');
      container.invalidate(translationProvider(request));
      expect(await container.read(translationProvider(request).future), 'HELLO WORLD');
      expect(service.calls, 1);

      final cache = TranslationCacheDao(database);
      final key = translationCacheKey(
        text: request.text,
        targetLanguage: 'zh',
        providerId: 'fake',
        model: 'fake-model',
      );
      expect(await cache.get(key), 'HELLO WORLD');
    });

    test('目标语言不同会生成不同的缓存键', () async {
      const zh = TranslationRequest(text: 'hello', providerId: 'fake');
      const en = TranslationRequest(text: 'hello', providerId: 'fake', targetLanguage: 'en');
      await container.read(translationProvider(zh).future);
      await container.read(translationProvider(en).future);
      expect(service.calls, 2);
    });

    test('纯文本同样经过流程并缓存', () async {
      const request = TranslationRequest(text: 'plain text', providerId: 'fake');
      expect(await container.read(translationProvider(request).future), 'PLAIN TEXT');
      container.invalidate(translationProvider(request));
      await container.read(translationProvider(request).future);
      expect(service.calls, 1);
    });

    test('空文本直接返回且不请求', () async {
      const request = TranslationRequest(text: '   ', providerId: 'fake');
      expect(await container.read(translationProvider(request).future), '   ');
      expect(service.calls, 0);
    });

    test('供应商未配置 API Key 时提示先填写', () async {
      container.dispose();
      container = createContainer(
        service: () => service,
        providers: <TranslationProviderConfig>[TranslationProviderConfig.deepSeek()],
      );
      const request = TranslationRequest(text: 'hi', providerId: 'deepseek');
      await expectLater(
        container.read(translationProvider(request).future),
        throwsA(
          isA<TranslationException>().having(
            (e) => e.userMessage,
            'userMessage',
            '请先在设置中填写翻译供应商的 API Key',
          ),
        ),
      );
      expect(service.calls, 0);
    });

    test('请求的供应商 ID 不存在时回退到首个可用供应商', () async {
      const request = TranslationRequest(text: 'hi', providerId: 'removed-id');
      expect(await container.read(translationProvider(request).future), 'HI');
      expect(service.calls, 1);
    });

    test('冷启动时等待供应商配置从磁盘加载完成，不会先经历「未配置」错误态', () async {
      container.dispose();
      await database.init();
      await TranslationProvidersDao(database).saveAll(<TranslationProviderConfig>[
        TranslationProviderConfig.deepSeek().copyWith(apiKey: 'sk-disk'),
      ]);
      // 不覆盖供应商列表：让 TranslationProviders 真正走一遍「默认值 → 异步加载」流程。
      container = createContainer(service: () => service, overrideProviders: false);
      const request = TranslationRequest(text: 'hi', providerId: 'deepseek');
      final states = <AsyncValue<String>>[];
      final subscription = container.listen(
        translationProvider(request),
        (_, next) => states.add(next),
      );
      expect(await container.read(translationProvider(request).future), 'HI');
      expect(service.calls, 1);
      expect(
        states.where((state) => state.hasError),
        isEmpty,
        reason: '已配置的供应商不应在加载期间被判定为未配置',
      );
      expect(states.last, isA<AsyncData<String>>());
      subscription.close();
    });

    test('翻译服务失败时异常原样抛出且不写缓存', () async {
      container.dispose();
      container = createContainer(service: _FailingService.new);
      const request = TranslationRequest(text: 'hi', providerId: 'fake');
      await expectLater(
        container.read(translationProvider(request).future),
        throwsA(isA<TranslationException>()),
      );
      final cache = TranslationCacheDao(database);
      final key = translationCacheKey(
        text: 'hi',
        targetLanguage: 'zh',
        providerId: 'fake',
        model: 'fake-model',
      );
      expect(await cache.get(key), isNull);
    });
  });

  group('translationRetry', () {
    test('只对网络类错误重试，最多两次', () {
      const network = NetworkException();
      const timeout = RequestTimeoutException();
      const translation = TranslationException();
      expect(translationRetry(0, network), const Duration(seconds: 1));
      expect(translationRetry(1, timeout), const Duration(seconds: 2));
      expect(translationRetry(2, network), isNull);
      expect(translationRetry(0, translation), isNull);
      expect(translationRetry(0, StateError('x')), isNull);
    });
  });
}
