import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import 'package:ming_store/app/theme/app_glyphs.dart';
import 'package:ming_store/app/theme/app_theme.dart';
import 'package:ming_store/core/providers/app_settings.dart';
import 'package:ming_store/core/providers/settings_provider.dart';
import 'package:ming_store/features/settings/l10n/settings_strings.dart';
import 'package:ming_store/features/settings/presentation/settings_scaffold.dart';

/// 外观：主题模式、主题色、液态玻璃档位。
class AppearanceSection extends ConsumerWidget {
  const AppearanceSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);
    return SettingsSection(
      title: SettingsStrings.appearance,
      glyph: AppGlyphs.library,
      children: <Widget>[
        SettingsSegmentedCard<AppThemeMode>(
          title: SettingsStrings.themeMode,
          segments: <(AppThemeMode, String)>[
            for (final mode in AppThemeMode.values) (mode, mode.label),
          ],
          value: settings.themeMode,
          onChanged: notifier.setThemeMode,
        ),
        _SeedColorCard(
          selected: settings.seedColor,
          onSelect: notifier.setSeedColor,
        ),
        SettingsSegmentedCard<LiquidGlassTier>(
          title: SettingsStrings.liquidGlass,
          segments: <(LiquidGlassTier, String)>[
            for (final tier in LiquidGlassTier.values) (tier, tier.label),
          ],
          value: settings.liquidGlassTier,
          onChanged: notifier.setLiquidGlassTier,
        ),
      ],
    );
  }
}

/// 主题色选择卡片：横排圆形色块，选中的带外圈与对勾。
class _SeedColorCard extends StatelessWidget {
  const _SeedColorCard({required this.selected, required this.onSelect});

  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return SettingsCardContainer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(SettingsStrings.seedColor, style: context.listTitleStyle),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final candidate in seedColorCandidates)
                _ColorSwatch(
                  argb: candidate,
                  isSelected: candidate == selected,
                  onPressed: () => onSelect(candidate),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 单个圆形色块（尺寸与选中态参照 FlClash 的主题色选择）。
class _ColorSwatch extends StatelessWidget {
  const _ColorSwatch({
    required this.argb,
    required this.isSelected,
    required this.onPressed,
  });

  static const double _size = 44;
  static const double _dot = 32;
  static const double _ring = 2.5;
  static const Duration _duration = Duration(milliseconds: 200);

  final int argb;
  final bool isSelected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final fill = Color(argb);
    final check = ThemeData.estimateBrightnessForColor(fill) == Brightness.dark
        ? Colors.white
        : Colors.black;
    return SizedBox.square(
      dimension: _size,
      child: PressSurface(
        fill: Colors.transparent,
        shape: AppShape.circle,
        ringStandsOff: isSelected,
        selected: isSelected,
        childFills: true,
        onPressed: onPressed,
        child: Semantics(
          label: fill.hex,
          selected: isSelected,
          button: true,
          child: Stack(
            alignment: Alignment.center,
            children: <Widget>[
              AnimatedOpacity(
                opacity: isSelected ? 1 : 0,
                duration: _duration,
                child: DecoratedBox(
                  decoration: ShapeDecoration(
                    shape: AppShape.circle.copyWith(
                      side: BorderSide(color: fill, width: _ring),
                    ),
                  ),
                  child: const SizedBox.expand(),
                ),
              ),
              SizedBox.square(
                dimension: _dot,
                child: DecoratedBox(
                  decoration: ShapeDecoration(color: fill, shape: AppShape.circle),
                ),
              ),
              AnimatedScale(
                scale: isSelected ? 1 : 0,
                duration: _duration,
                curve: Curves.easeOutBack,
                child: GlyphIcon(Glyphs.check, size: 18, fill: 1, color: check),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
