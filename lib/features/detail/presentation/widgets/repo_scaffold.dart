import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import 'package:ming_store/app/router/app_pages.dart';
import 'package:ming_store/core/network/github_models.dart';
import 'package:ming_store/shared/widgets/external_link.dart';
import 'package:ming_store/shared/widgets/repo_card.dart';
import 'package:ming_store/features/detail/l10n/detail_strings.dart';

final Listenable _noChange = Listenable.merge(const <Listenable>[]);

/// 为 PrismScaffold 组装页面顶栏。
///
/// prism_ui 的 [AppBar] 本身不是 `PreferredSizeWidget`，需要由 [ScaffoldBar] 包裹；
/// 顶栏无独立刷新状态，这里不接加载指示条。
ScaffoldBar pageBar({required WidgetBuilder builder}) => ScaffoldBar(
  isCompact: false,
  listenable: _noChange,
  loading: const AlwaysStoppedAnimation<bool>(false),
  builder: builder,
);

/// 子页面通用骨架：返回按钮 + 标题 + 可选操作，body 在悬浮栏下方滚动。
class RepoScaffold extends StatelessWidget {
  const RepoScaffold({
    super.key,
    required this.title,
    required this.body,
    this.actions = const [],
    this.foot,
    this.footInset = 0,
  });

  final String title;
  final Widget body;
  final List<Widget> actions;
  final Widget? foot;
  final double footInset;

  @override
  Widget build(BuildContext context) {
    return PrismScaffold(
      bar: pageBar(
        builder: (context) => AppBar(
          leading: IconButton(
            tooltip: DetailStrings.back,
            // 通过深链直接打开时没有上一页，此时回到首页而不是抛出 GoError。
            onPressed: () => popOrGoHome(context),
            icon: GlyphIcon(Glyphs.backFor(defaultTargetPlatform)),
          ),
          title: Text(title),
          actions: actions,
        ),
      ),
      foot: foot,
      footInset: footInset,
      body: body,
    );
  }
}

/// 正文首行：为悬浮栏与栏下留白预留的高度。
///
/// 必须放在 PrismScaffold 的 body 之内构建，才能读到栏的实际高度。
class PageTopInset extends StatelessWidget {
  const PageTopInset({super.key, this.extra = 0});

  /// 栏下留白之外额外追加的高度。
  final double extra;

  @override
  Widget build(BuildContext context) {
    return SizedBox(height: context.contentTopPadding + extra);
  }
}

/// 复制文本到剪贴板并提示。
void copyToClipboard(BuildContext context, String text) {
  unawaited(Clipboard.setData(ClipboardData(text: text)));
  BannerHost.maybeOf(context)?.show(
    DetailStrings.copied,
    level: BannerLevel.success,
  );
}

/// 用户头像（圆形，走 gh-proxy 加速）。
class UserAvatar extends StatelessWidget {
  const UserAvatar({
    super.key,
    required this.url,
    this.size = 40,
    this.onTap,
  });

  final String url;
  final double size;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final image = RepoAvatar(url: url, size: size);
    if (onTap == null) {
      return image;
    }
    return IconButton(
      onPressed: onTap,
      padding: EdgeInsets.zero,
      icon: image,
    );
  }
}

/// 用户行：头像 + 用户名 + 可选副标题，点击在浏览器打开用户页。
class UserTile extends StatelessWidget {
  const UserTile({
    super.key,
    required this.user,
    this.subtitle,
    this.trailing,
    this.onTap,
  });

  final GitHubUser user;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return PressRegion(
      onTap: onTap ?? () => openExternalLink(context, user.htmlUrl),
      child: ListRow(
        leading: UserAvatar(url: user.avatarUrl),
        title: Text(user.login.isEmpty ? '-' : user.login),
        subtitle: subtitle == null ? null : Text(subtitle!),
        trailing: trailing,
      ),
    );
  }
}
