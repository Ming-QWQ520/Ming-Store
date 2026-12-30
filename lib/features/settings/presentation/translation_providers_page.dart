import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import 'package:ming_store/app/router/route_paths.dart';
import 'package:ming_store/app/theme/app_glyphs.dart';
import 'package:ming_store/core/providers/settings_provider.dart';
import 'package:ming_store/core/translation/translation_models.dart';
import 'package:ming_store/core/translation/translation_providers_notifier.dart';
import 'package:ming_store/shared/l10n/common_strings.dart';
import 'package:ming_store/features/settings/l10n/settings_strings.dart';
import 'package:ming_store/features/settings/presentation/settings_actions.dart';
import 'package:ming_store/features/settings/presentation/settings_scaffold.dart';

/// 供应商编辑页地址；[providerId] 为空表示新建。
String providerEditLocation(String? providerId) => Uri(
  path: RoutePaths.translationProviderEdit,
  queryParameters: <String, String>{
    if (providerId != null && providerId.isNotEmpty) 'providerId': providerId,
  },
).toString();

/// 翻译供应商列表：名称、模型、是否已配置、是否当前使用；可添加 / 编辑 / 删除 / 设为当前。
class TranslationProvidersPage extends ConsumerWidget {
  const TranslationProvidersPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final providers = ref.watch(translationProvidersProvider);
    final activeId = ref.watch(activeTranslationProviderIdProvider);
    final canDelete = providers.length > 1;
    return SettingsScaffold(
      title: SettingsStrings.providerListTitle,
      sections: <Widget>[
        SettingsSection(
          title: SettingsStrings.translationProviders,
          glyph: AppGlyphs.language,
          children: <Widget>[
            for (final provider in providers)
              _ProviderRow(
                provider: provider,
                isActive: provider.id == activeId,
                canDelete: canDelete,
                onEdit: () => context.push(providerEditLocation(provider.id)),
                onSetActive: () => _setActive(context, ref, provider),
                onDelete: () => _delete(context, ref, provider),
              ),
          ],
        ),
        Padding(
          padding: context.listInsets.page(),
          child: FilledButton.icon(
            onPressed: () => context.push(providerEditLocation(null)),
            icon: const GlyphIcon(AppGlyphs.add, fill: 1),
            label: const Text(SettingsStrings.addProvider),
          ),
        ),
      ],
    );
  }

  Future<void> _setActive(
    BuildContext context,
    WidgetRef ref,
    TranslationProviderConfig provider,
  ) async {
    await ref.read(settingsProvider.notifier).setActiveTranslationProviderId(provider.id);
    if (context.mounted) {
      showBanner(context, SettingsStrings.providerSetActive);
    }
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    TranslationProviderConfig provider,
  ) async {
    final confirmed = await showConfirmDialog(
      context,
      title: SettingsStrings.deleteProviderTitle,
      message: SettingsStrings.deleteProviderMessage(provider.name),
      confirmText: CommonStrings.delete,
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;
    // 再次确认数量：列表可能在上一次构建后发生了变化。
    final remaining = ref.read(translationProvidersProvider);
    if (remaining.length <= 1) {
      showBanner(context, SettingsStrings.lastProviderHint, level: BannerLevel.warning);
      return;
    }
    await ref.read(translationProvidersProvider.notifier).remove(provider.id);
    if (context.mounted) showBanner(context, SettingsStrings.providerDeleted);
  }
}

class _ProviderRow extends StatelessWidget {
  const _ProviderRow({
    required this.provider,
    required this.isActive,
    required this.canDelete,
    required this.onEdit,
    required this.onSetActive,
    required this.onDelete,
  });

  final TranslationProviderConfig provider;
  final bool isActive;
  final bool canDelete;
  final VoidCallback onEdit;
  final VoidCallback onSetActive;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return DecorationListItem(
      leading: GlyphIcon(isActive ? AppGlyphs.verified : AppGlyphs.language),
      title: Text(provider.name),
      subtitle: Text(
        '${provider.model} · ${provider.isConfigured ? SettingsStrings.configured : SettingsStrings.notConfigured}',
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (isActive)
            TonalChip(
              label: SettingsStrings.currentProvider,
              color: colorScheme.primary,
              foregroundColor: colorScheme.onPrimary,
            )
          else
            IconButton(
              tooltip: SettingsStrings.setActiveProvider,
              onPressed: onSetActive,
              icon: GlyphIcon(AppGlyphs.checkCircle, size: 20),
            ),
          if (canDelete) ...<Widget>[
            const SizedBox(width: 4),
            IconButton(
              tooltip: CommonStrings.delete,
              onPressed: onDelete,
              icon: GlyphIcon(AppGlyphs.delete, size: 20),
            ),
          ],
        ],
      ),
      onPressed: onEdit,
    );
  }
}
