import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:prism_ui/prism_ui.dart';

import 'package:ming_store/app/router/route_paths.dart';
import 'package:ming_store/app/theme/app_glyphs.dart';
import 'package:ming_store/core/providers/settings_provider.dart';
import 'package:ming_store/core/translation/translation_models.dart';
import 'package:ming_store/core/translation/translation_providers_notifier.dart';
import 'package:ming_store/features/settings/l10n/settings_strings.dart';
import 'package:ming_store/features/settings/presentation/settings_scaffold.dart';

/// 翻译：自动翻译描述、README 默认译文、翻译供应商入口。
class TranslationSection extends ConsumerWidget {
  const TranslationSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);
    final providers = ref.watch(translationProvidersProvider);
    final active = _activeProvider(providers, settings.activeTranslationProviderId);
    return SettingsSection(
      title: SettingsStrings.translation,
      glyph: AppGlyphs.language,
      toneOf: (glyph) => GlyphTone.data,
      children: <Widget>[
        SettingsSwitchRow(
          icon: AppGlyphs.language,
          title: SettingsStrings.autoTranslate,
          subtitle: SettingsStrings.autoTranslateDescription,
          value: settings.autoTranslate,
          onChanged: notifier.setAutoTranslate,
        ),
        SettingsSwitchRow(
          icon: AppGlyphs.file,
          title: SettingsStrings.preferTranslatedReadme,
          subtitle: SettingsStrings.preferTranslatedReadmeDescription,
          value: settings.preferTranslatedReadme,
          onChanged: notifier.setPreferTranslatedReadme,
        ),
        SettingsLinkRow(
          icon: AppGlyphs.verified,
          title: SettingsStrings.translationProviders,
          subtitle: active == null
              ? SettingsStrings.translationProvidersDescription
              : '${active.name} · ${active.isConfigured ? SettingsStrings.keyConfigured : SettingsStrings.keyMissing}',
          onPressed: () => context.push(RoutePaths.translationProviders),
        ),
      ],
    );
  }

  /// 当前使用的供应商；配置的 ID 不存在时退回列表首个。
  static TranslationProviderConfig? _activeProvider(
    List<TranslationProviderConfig> providers,
    String activeId,
  ) {
    for (final provider in providers) {
      if (provider.id == activeId) return provider;
    }
    return providers.isEmpty ? null : providers.first;
  }
}
