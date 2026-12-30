import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:prism_ui/prism_ui.dart';

import 'package:ming_store/app/theme/app_glyphs.dart';
import 'package:ming_store/features/settings/application/package_info_provider.dart';
import 'package:ming_store/features/settings/l10n/settings_strings.dart';
import 'package:ming_store/features/settings/presentation/settings_actions.dart';
import 'package:ming_store/features/settings/presentation/settings_scaffold.dart';

/// 关于：版本号、开源协议、致谢。
class AboutSection extends ConsumerWidget {
  const AboutSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final packageInfo = ref.watch(packageInfoProvider);
    return SettingsSection(
      title: SettingsStrings.about,
      glyph: AppGlyphs.verified,
      toneOf: (glyph) => GlyphTone.system,
      children: <Widget>[
        SettingsValueRow(
          icon: AppGlyphs.appsList,
          title: SettingsStrings.version,
          value: _versionText(packageInfo),
        ),
        SettingsLinkRow(
          icon: AppGlyphs.file,
          title: SettingsStrings.license,
          trailingText: SettingsStrings.licenseName,
          onPressed: () => openExternalUrl(context, SettingsStrings.licenseUrl),
        ),
        SettingsLinkRow(
          icon: AppGlyphs.star,
          title: SettingsStrings.acknowledgements,
          subtitle: SettingsStrings.ackKomiStoreDescription,
          trailingText: SettingsStrings.ackKomiStore,
          onPressed: () => openExternalUrl(context, SettingsStrings.komiStoreUrl),
        ),
        SettingsLinkRow(
          icon: AppGlyphs.settings,
          title: SettingsStrings.ackFlClash,
          subtitle: SettingsStrings.ackFlClashDescription,
          onPressed: () => openExternalUrl(context, SettingsStrings.flclashUrl),
        ),
        SettingsLinkRow(
          icon: AppGlyphs.library,
          title: SettingsStrings.ackPrismUi,
          subtitle: SettingsStrings.ackPrismUiDescription,
          onPressed: () => openExternalUrl(context, SettingsStrings.prismUiUrl),
        ),
      ],
    );
  }

  String _versionText(AsyncValue<PackageInfo> info) => info.when(
    data: (value) => '${value.version} (${value.buildNumber})',
    loading: () => SettingsStrings.versionUnknown,
    error: (_, _) => SettingsStrings.versionUnknown,
  );
}
