import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ming_store/core/error/app_exception.dart';
import 'package:ming_store/core/network/github_models.dart';
import 'package:ming_store/core/providers/app_settings.dart';
import 'package:ming_store/core/translation/translation_models.dart';
import 'package:ming_store/core/translation/translation_provider.dart';
import 'package:ming_store/features/feed/l10n/feed_strings.dart';
import 'package:ming_store/shared/utils/format_utils.dart';
import 'package:ming_store/shared/widgets/repo_card.dart';
import 'package:prism_ui/prism_ui.dart';

import 'package:ming_store/test/helpers/test_app.dart';
import 'package:ming_store/test/features/fake_github_api.dart';
import 'package:ming_store/test/features/test_support.dart';

void main() {
  late FakeGitHubApi api;
  late InMemoryFavoritesStore favorites;

  setUp(() {
    api = FakeGitHubApi();
    favorites = InMemoryFavoritesStore();
  });

  Future<void> pumpCard(
    WidgetTester tester, {
    required GitHubRepo repo,
    List<Override> overrides = const <Override>[],
    AppSettings? settings,
    bool configuredTranslation = false,
  }) async {
    usePhoneWindowSize(tester);
    await tester.pumpWidget(
      await buildTestApp(
        child: Center(
          child: SizedBox(width: 400, child: RepoCard(repo: repo)),
        ),
        overrides: <Override>[
          ...commonOverrides(api, favorites: favorites),
          // 同一 Provider 不能覆盖两次，按用例选择已配置 / 未配置的供应商。
          configuredTranslation
              ? configuredTranslationProviders()
              : unconfiguredTranslationProviders(),
          ...overrides,
        ],
        settings: settings,
      ),
    );
    await tester.pump();
  }

  testWidgets('渲染名称、Star、语言、更新时间与 topics', (tester) async {
    final repo = api.repoOf(
      'ming',
      'store',
      stars: 1234,
      language: 'Dart',
      topics: const <String>['flutter', 'store', 'app', 'extra'],
      pushedAt: DateTime(2026, 12, 29),
    );
    await pumpCard(tester, repo: repo);

    expect(find.text('ming/store'), findsOneWidget);
    expect(find.text('ming'), findsOneWidget);
    expect(find.text('Description of store'), findsOneWidget);
    expect(find.text('${FeedStrings.starLabel} ${formatCount(1234)}'), findsOneWidget);
    expect(find.text('Dart'), findsOneWidget);
    expect(find.textContaining(FeedStrings.updatedPrefix), findsOneWidget);
    expect(find.text('flutter'), findsOneWidget);
    expect(find.text('store'), findsOneWidget);
    expect(find.text('app'), findsOneWidget);
    // 只显示前 3 个 topic。
    expect(find.text('extra'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('开启自动翻译且供应商已配置时显示译文', (tester) async {
    final repo = api.repoOf('ming', 'store');
    await pumpCard(
      tester,
      repo: repo,
      configuredTranslation: true,
      overrides: <Override>[
        translationProvider(
          TranslationRequest(text: repo.description, providerId: 'deepseek'),
        ).overrideWith((ref) async => '商店应用'),
      ],
    );
    await tester.pump();

    expect(find.byKey(const Key('repo-description-translated')), findsOneWidget);
    expect(find.text('商店应用'), findsOneWidget);
    expect(find.text(repo.description), findsNothing);
  });

  testWidgets('翻译失败时显示原文', (tester) async {
    final repo = api.repoOf('ming', 'store');
    await pumpCard(
      tester,
      repo: repo,
      configuredTranslation: true,
      overrides: <Override>[
        translationProvider(
          TranslationRequest(text: repo.description, providerId: 'deepseek'),
        ).overrideWith((ref) async => throw const TranslationException()),
      ],
    );
    await tester.pump();

    expect(find.byKey(const Key('repo-description')), findsOneWidget);
    expect(find.text(repo.description), findsOneWidget);
  });

  testWidgets('关闭自动翻译时显示原文且不请求翻译', (tester) async {
    final repo = api.repoOf('ming', 'store');
    var translationCalls = 0;
    await pumpCard(
      tester,
      repo: repo,
      configuredTranslation: true,
      overrides: <Override>[
        translationProvider(
          TranslationRequest(text: repo.description, providerId: 'deepseek'),
        ).overrideWith((ref) async {
          translationCalls++;
          return '商店应用';
        }),
      ],
      settings: AppSettings.defaults().copyWith(autoTranslate: false),
    );
    await tester.pump();

    expect(find.text(repo.description), findsOneWidget);
    expect(translationCalls, 0);
  });

  testWidgets('点击收藏按钮切换收藏状态并持久化', (tester) async {
    final repo = api.repoOf('ming', 'store');
    await pumpCard(tester, repo: repo);

    final favoriteKey = ValueKey<String>('favorite-${repo.fullName}');
    IconButton button() => tester.widget<IconButton>(find.byKey(favoriteKey));
    expect(button().isSelected, isFalse);
    expect(favorites.values, isEmpty);

    await tester.tap(find.byKey(favoriteKey));
    await tester.pump();
    expect(favorites.values, <String>{'ming/store'});
    expect(button().isSelected, isTrue);

    await tester.tap(find.byKey(favoriteKey));
    await tester.pump();
    expect(favorites.values, isEmpty);
    expect(button().isSelected, isFalse);
  });
}
