import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart';

import 'package:ming_store/app/theme/app_glyphs.dart';
import 'package:ming_store/core/providers/settings_provider.dart';
import 'package:ming_store/features/settings/l10n/settings_strings.dart';
import 'package:ming_store/features/settings/presentation/settings_actions.dart';
import 'package:ming_store/features/settings/presentation/settings_scaffold.dart';

/// 网络：gh-proxy 加速开关、加速说明、可选 GitHub 令牌。
class NetworkSection extends ConsumerWidget {
  const NetworkSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);
    final hasToken = settings.githubToken.isNotEmpty;
    return SettingsSection(
      title: SettingsStrings.network,
      glyph: AppGlyphs.download,
      toneOf: (glyph) => glyph == AppGlyphs.key
          ? GlyphTone.system
          : GlyphTone.connection,
      children: <Widget>[
        SettingsSwitchRow(
          icon: AppGlyphs.download,
          title: SettingsStrings.useGhProxy,
          subtitle: SettingsStrings.useGhProxyDescription,
          value: settings.useGhProxy,
          onChanged: notifier.setUseGhProxy,
        ),
        SettingsLinkRow(
          icon: AppGlyphs.openExternal,
          title: SettingsStrings.ghProxyDocs,
          onPressed: () =>
              openExternalUrl(context, SettingsStrings.ghProxyDocsUrl),
        ),
        SettingsLinkRow(
          icon: AppGlyphs.key,
          title: SettingsStrings.githubToken,
          subtitle: SettingsStrings.githubTokenDescription,
          trailingText: hasToken
              ? SettingsStrings.githubTokenSet
              : SettingsStrings.githubTokenNotSet,
          onPressed: () => _editToken(context, ref, settings.githubToken),
        ),
      ],
    );
  }

  Future<void> _editToken(
    BuildContext context,
    WidgetRef ref,
    String current,
  ) async {
    final result = await showTextInputDialog(
      context,
      title: SettingsStrings.githubToken,
      initialValue: current,
      hintText: SettingsStrings.githubTokenHint,
      obscureText: true,
    );
    // 用户取消时不改动；清空输入表示删除令牌。
    if (result == null || !context.mounted) return;
    await ref.read(settingsProvider.notifier).setGithubToken(result);
  }
}
