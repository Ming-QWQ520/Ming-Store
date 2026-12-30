import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart';

import 'package:ming_store/app/theme/app_glyphs.dart';
import 'package:ming_store/core/providers/settings_provider.dart';
import 'package:ming_store/features/settings/l10n/settings_strings.dart';
import 'package:ming_store/features/settings/presentation/settings_about_section.dart';
import 'package:ming_store/features/settings/presentation/settings_appearance_section.dart';
import 'package:ming_store/features/settings/presentation/settings_network_section.dart';
import 'package:ming_store/features/settings/presentation/settings_scaffold.dart';
import 'package:ming_store/features/settings/presentation/settings_translation_section.dart';

/// 设置页：外观 / 网络 / 下载 / 翻译 / 关于（布局仿照 FlClash 的主题页）。
class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SettingsScaffold(
      title: SettingsStrings.title,
      sections: const <Widget>[
        AppearanceSection(),
        NetworkSection(),
        DownloadSection(),
        TranslationSection(),
        AboutSection(),
      ],
    );
  }
}

/// 下载：灵动岛开关、首页每次加载数量。
class DownloadSection extends ConsumerWidget {
  const DownloadSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);
    return SettingsSection(
      title: SettingsStrings.download,
      glyph: AppGlyphs.download,
      toneOf: (glyph) => GlyphTone.connection,
      children: <Widget>[
        SettingsSwitchRow(
          icon: AppGlyphs.download,
          title: SettingsStrings.dynamicIsland,
          subtitle: SettingsStrings.dynamicIslandDescription,
          value: settings.dynamicIslandEnabled,
          onChanged: notifier.setDynamicIslandEnabled,
        ),
        _PageSizeCard(
          value: settings.feedPageSize,
          onChanged: notifier.setFeedPageSize,
        ),
      ],
    );
  }
}

/// 首页每次加载数量（10–20）滑杆；拖动结束后再持久化。
class _PageSizeCard extends StatefulWidget {
  const _PageSizeCard({required this.value, required this.onChanged});

  final int value;
  final ValueChanged<int> onChanged;

  @override
  State<_PageSizeCard> createState() => _PageSizeCardState();
}

class _PageSizeCardState extends State<_PageSizeCard> {
  /// 拖动中的临时值；为 null 时跟随设置值。
  int? _dragging;

  @override
  void didUpdateWidget(_PageSizeCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) _dragging = null;
  }

  @override
  Widget build(BuildContext context) {
    final shown = _dragging ?? widget.value;
    return SettingsCardContainer(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(SettingsStrings.feedPageSize, style: context.listTitleStyle),
              ),
              Text(
                SettingsStrings.feedPageSizeValue(shown),
                style: context.listValueStyle,
              ),
            ],
          ),
          Slider(
            value: shown.toDouble(),
            min: 10,
            max: 20,
            divisions: 10,
            label: '$shown',
            onChanged: (value) => setState(() => _dragging = value.round()),
            onChangeEnd: (value) {
              setState(() => _dragging = null);
              widget.onChanged(value.round());
            },
          ),
        ],
      ),
    );
  }
}
