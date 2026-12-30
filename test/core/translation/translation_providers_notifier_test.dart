import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ming_store/core/database/app_database.dart';
import 'package:ming_store/core/database/translation_providers_dao.dart';
import 'package:ming_store/core/providers/database_provider.dart';
import 'package:ming_store/core/translation/translation_models.dart';
import 'package:ming_store/core/translation/translation_providers_notifier.dart';
import 'package:sqflite_common_ffi/sqflite_common_ffi.dart';

void main() {
  late AppDatabase database;
  late ProviderContainer container;

  setUpAll(sqfliteFfiInit);

  setUp(() {
    databaseFactory = databaseFactoryFfi;
    database = AppDatabase.memory();
    container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWith((ref) => database)],
    );
  });

  tearDown(() async {
    container.dispose();
    await database.close();
  });

  TranslationProviders notifier() =>
      container.read(translationProvidersProvider.notifier);

  List<TranslationProviderConfig> state() =>
      container.read(translationProvidersProvider);

  test('首次启动写入并返回默认 DeepSeek 供应商', () async {
    expect(state(), <TranslationProviderConfig>[TranslationProviderConfig.deepSeek()]);
    await notifier().ready;
    expect(state().single.id, 'deepseek');
    expect(await TranslationProvidersDao(database).loadAll(), hasLength(1));
  });

  test('build 从数据库加载已保存的供应商', () async {
    await database.init();
    final saved = TranslationProviderConfig.deepSeek().copyWith(apiKey: 'sk-1');
    await TranslationProvidersDao(database).saveAll(<TranslationProviderConfig>[
      saved,
      saved.copyWith(id: 'other', name: 'Other'),
    ]);
    container.invalidate(appDatabaseProvider);
    await notifier().ready;
    expect(state().map((c) => c.id), <String>['deepseek', 'other']);
    expect(state().first.apiKey, 'sk-1');
    expect(notifier().byId('other')?.name, 'Other');
    expect(notifier().byId('missing'), isNull);
  });

  test('upsert 新增、更新并持久化', () async {
    final custom = TranslationProviderConfig.deepSeek().copyWith(
      id: 'custom',
      name: 'Custom',
      apiKey: 'sk-custom',
    );
    await notifier().upsert(custom);
    expect(state().map((c) => c.id), <String>['deepseek', 'custom']);
    await notifier().upsert(custom.copyWith(model: 'm2'));
    expect(state(), hasLength(2));
    expect(notifier().byId('custom')?.model, 'm2');
    final stored = await TranslationProvidersDao(database).loadAll();
    expect(stored.map((c) => c.id), <String>['deepseek', 'custom']);
    expect(stored.last.model, 'm2');
  });

  test('remove 删除供应商，但不允许删除最后一个', () async {
    await notifier().upsert(TranslationProviderConfig.deepSeek().copyWith(id: 'b'));
    await notifier().remove('deepseek');
    expect(state().map((c) => c.id), <String>['b']);
    await notifier().remove('b');
    expect(state().map((c) => c.id), <String>['b']);
    expect(await TranslationProvidersDao(database).loadAll(), hasLength(1));
  });
}
