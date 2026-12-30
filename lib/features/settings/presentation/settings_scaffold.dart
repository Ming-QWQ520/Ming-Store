import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import 'package:ming_store/app/router/route_paths.dart';
import 'package:ming_store/app/theme/app_glyphs.dart';
import 'package:ming_store/shared/l10n/common_strings.dart';

/// 设置类页面的通用骨架：顶部导航栏（自带返回）+ 按间距排列的分组。
class SettingsScaffold extends StatelessWidget {
  const SettingsScaffold({
    super.key,
    required this.title,
    required this.sections,
  });

  final String title;
  final List<Widget> sections;

  static final Listenable _noChange = Listenable.merge(const <Listenable>[]);
  static const ValueListenable<bool> _notLoading = AlwaysStoppedAnimation<bool>(false);

  @override
  Widget build(BuildContext context) {
    return PrismScaffold(
      bar: ScaffoldBar(
        isCompact: false,
        listenable: _noChange,
        loading: _notLoading,
        builder: _buildBar,
      ),
      body: ListView(
        padding: EdgeInsets.only(
          top: context.appBarInset,
          bottom: 32 + context.bottomInset,
        ),
        children: <Widget>[
          for (final (index, section) in sections.indexed) ...<Widget>[
            if (index > 0) const SizedBox(height: infoSectionSpacing),
            section,
          ],
        ],
      ),
    );
  }

  Widget _buildBar(BuildContext context) {
    final compact = isCompactBar(context, ViewScope.isMobileOf(context));
    return AppBar(
      leading: Padding(
        padding: EdgeInsetsDirectional.only(
          start: appBarActionInset(context, compact),
        ),
        child: AppBarActionButton(
          data: IconButtonData(
            glyph: Glyphs.backFor(defaultTargetPlatform),
            tooltip: CommonStrings.back,
            onPressed: () => _goBack(context),
          ),
        ),
      ),
      title: Text(title),
    );
  }

  /// 有上级页面时返回，否则回到首页（该页可能是通过深链直接打开的）。
  static void _goBack(BuildContext context) {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(RoutePaths.feed);
    }
  }
}

/// 一个设置分组：分组标题（带图标）+ 分组卡片内的若干行。
class SettingsSection extends StatelessWidget {
  const SettingsSection({
    super.key,
    required this.title,
    required this.glyph,
    required this.children,
    this.footer,
    this.toneOf = _defaultToneOf,
  });

  final String title;
  final Glyph glyph;
  final List<Widget> children;
  final String? footer;

  /// 行首图标的底色色调（iOS 设置风格的彩色图标底板）。
  final GlyphTone Function(Glyph glyph) toneOf;

  static GlyphTone _defaultToneOf(Glyph glyph) => GlyphTone.settings;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        InfoHeader(info: Info(label: title, glyph: glyph)),
        Padding(
          padding: context.listInsets.page(top: infoSectionContentGap),
          child: ListLeadingStyle(
            toneOf: toneOf,
            child: generateGroup(children),
          ),
        ),
        if (footer != null) ListFooter(text: footer!, last: true),
      ],
    );
  }
}

/// 带开关的设置行（点击整行或开关均可切换）。
class SettingsSwitchRow extends StatelessWidget {
  const SettingsSwitchRow({
    super.key,
    required this.icon,
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
  });

  final Glyph icon;
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return DecorationListItem(
      leading: GlyphIcon(icon),
      title: Text(title),
      subtitle: subtitle == null ? null : Text(subtitle!),
      trailing: Switch(value: value, onChanged: onChanged),
      onPressed: () => onChanged(!value),
    );
  }
}

/// 点击后跳转的设置行（右侧带箭头）。
class SettingsLinkRow extends StatelessWidget {
  const SettingsLinkRow({
    super.key,
    required this.icon,
    required this.title,
    required this.onPressed,
    this.subtitle,
    this.trailingText,
  });

  final Glyph icon;
  final String title;
  final String? subtitle;

  /// 显示在箭头左侧的当前值。
  final String? trailingText;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return DecorationListItem(
      leading: GlyphIcon(icon),
      title: Text(title),
      subtitle: subtitle == null ? null : Text(subtitle!),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (trailingText != null) ...<Widget>[
            Text(trailingText!, style: context.listValueStyle),
            const SizedBox(width: 6),
          ],
          GlyphIcon(
            AppGlyphs.chevronForward,
            size: 20,
            color: colorScheme.onSurfaceVariant,
          ),
        ],
      ),
      onPressed: onPressed,
    );
  }
}

/// 只展示当前值、不可点击的设置行（如版本号）。
class SettingsValueRow extends StatelessWidget {
  const SettingsValueRow({
    super.key,
    required this.icon,
    required this.title,
    required this.value,
    this.subtitle,
  });

  final Glyph icon;
  final String title;
  final String? subtitle;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Card(
      inert: true,
      shape: AppShape.of(listItemRadiusOf(ItemPositionProvider.of(context)?.position)),
      child: ListRow(
        leading: GlyphIcon(icon),
        title: Text(title),
        subtitle: subtitle == null ? null : Text(subtitle!),
        trailing: Text(value, style: context.listValueStyle),
      ),
    );
  }
}

/// 分组卡片内的分段选择（标题 + SegmentedControl）。
class SettingsSegmentedCard<T> extends StatelessWidget {
  const SettingsSegmentedCard({
    super.key,
    required this.title,
    required this.segments,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final List<(T, String)> segments;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return SettingsCardContainer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(title, style: context.listTitleStyle),
          const SizedBox(height: 10),
          SegmentedControl<T>(
            segments: segments,
            value: value,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

/// 自定义分组卡片容器：与分组列表同级的凸起表面、同款圆角。
class SettingsCardContainer extends StatelessWidget {
  const SettingsCardContainer({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final level = context.raisedSurfaceLevel;
    return SurfaceScope(
      level: level,
      child: Container(
        padding: padding,
        decoration: ShapeDecoration(
          color: level.colorOf(colorScheme),
          shape: AppShape.all(AppCorner.listGroup),
        ),
        child: child,
      ),
    );
  }
}
