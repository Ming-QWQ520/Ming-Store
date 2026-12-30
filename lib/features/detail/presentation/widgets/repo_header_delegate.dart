import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart';

import 'package:ming_store/app/theme/app_glyphs.dart';
import 'package:ming_store/core/network/github_models.dart';
import 'package:ming_store/shared/utils/format_utils.dart';
import 'package:ming_store/shared/widgets/external_link.dart';
import 'package:ming_store/features/feed/data/favorites_providers.dart';
import 'package:ming_store/features/detail/l10n/detail_strings.dart';
import 'package:ming_store/features/detail/presentation/widgets/detail_tab_bar.dart';
import 'package:ming_store/features/detail/presentation/widgets/repo_header_rows.dart';
import 'package:ming_store/features/detail/presentation/widgets/repo_scaffold.dart';

/// 头部尺寸：信息区高度固定，使 [SliverPersistentHeader] 的范围可确定。
abstract final class RepoHeaderMetrics {
  static const double tabHeight = 44.0;
  static const double infoHeight = 264.0;
}

/// 可折叠头部：悬浮栏留白 + 仓库信息 + Tab 行。
///
/// 向上滚动时信息区从底部逐渐裁掉，Tab 行始终停留在悬浮栏正下方。
class RepoHeaderDelegate extends SliverPersistentHeaderDelegate {
  RepoHeaderDelegate({
    required this.repo,
    required this.branch,
    required this.barInset,
    required this.tabBar,
    required this.onStatTap,
    required this.showOriginalDescription,
    required this.onToggleDescription,
  });

  final GitHubRepo repo;
  final String branch;
  final double barInset;
  final Widget tabBar;
  final ValueChanged<DetailTab> onStatTap;

  /// 简介是否显示原文（由页面持有，折叠重建时保持）。
  final ValueListenable<bool> showOriginalDescription;
  final VoidCallback onToggleDescription;

  @override
  double get maxExtent => barInset + RepoHeaderMetrics.infoHeight + RepoHeaderMetrics.tabHeight;

  @override
  double get minExtent => barInset + RepoHeaderMetrics.tabHeight;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    final infoHeight = RepoHeaderMetrics.infoHeight;
    final infoVisible = math.max(0.0, infoHeight - shrinkOffset);
    final collapsed = shrinkOffset >= infoHeight - 0.5;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        border: collapsed
            ? Border(bottom: Divider.createBorderSide(context))
            : null,
      ),
      child: Column(
        children: [
          SizedBox(height: barInset),
          SizedBox(
            height: infoVisible,
            width: double.infinity,
            child: ClipRect(
              // 信息区按自然高度布局并从底部裁切：文字放大时不会触发溢出异常。
              child: OverflowBox(
                alignment: Alignment.topLeft,
                minHeight: 0,
                maxHeight: double.infinity,
                child: RepoHeaderInfo(
                  repo: repo,
                  branch: branch,
                  onStatTap: onStatTap,
                  showOriginalDescription: showOriginalDescription,
                  onToggleDescription: onToggleDescription,
                ),
              ),
            ),
          ),
          SizedBox(height: RepoHeaderMetrics.tabHeight, width: double.infinity, child: tabBar),
        ],
      ),
    );
  }

  @override
  bool shouldRebuild(covariant RepoHeaderDelegate oldDelegate) =>
      oldDelegate.repo != repo ||
      oldDelegate.branch != branch ||
      oldDelegate.barInset != barInset ||
      oldDelegate.tabBar != tabBar;
}

/// 头部信息区：仓库主、全名与操作、简介、标签 / 分支、统计。
class RepoHeaderInfo extends ConsumerWidget {
  const RepoHeaderInfo({
    super.key,
    required this.repo,
    required this.branch,
    required this.onStatTap,
    required this.showOriginalDescription,
    required this.onToggleDescription,
  });

  final GitHubRepo repo;
  final String branch;
  final ValueChanged<DetailTab> onStatTap;
  final ValueListenable<bool> showOriginalDescription;
  final VoidCallback onToggleDescription;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colorScheme = Theme.of(context).colorScheme;
    final caption = AppTextStyle.footnote.of(context).copyWith(
      color: colorScheme.onSurfaceVariant,
    );
    final isFavorite = ref.watch(
      favoritesProvider.select((set) => set.contains(repo.fullName)),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          // 1. 仓库主：头像（点击打开用户页）、用户名、类型标识、收藏
          Row(
            spacing: 12,
            children: [
              UserAvatar(
                url: repo.avatarUrl,
                size: 48,
                onTap: () => openExternalLink(context, repo.owner.htmlUrl),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 4,
                  children: [
                    PressRegion(
                      onTap: () => openExternalLink(context, repo.owner.htmlUrl),
                      shape: AppShape.xs,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Text(
                          repo.ownerLogin,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyle.headline.of(context, emphasized: true),
                        ),
                      ),
                    ),
                    TonalChip(
                      label: repo.owner.isOrganization
                          ? DetailStrings.organization
                          : DetailStrings.user,
                      color: colorScheme.secondaryContainer,
                      foregroundColor: colorScheme.onSecondaryContainer,
                    ),
                  ],
                ),
              ),
              IconButton(
                key: ValueKey<String>('detail-favorite-${repo.fullName}'),
                tooltip: isFavorite
                    ? DetailStrings.unfavorite
                    : DetailStrings.favorite,
                isSelected: isFavorite,
                onPressed: () => ref.read(favoritesProvider.notifier).toggle(repo.fullName),
                icon: const GlyphIcon(AppGlyphs.star),
                selectedIcon: const GlyphIcon(AppGlyphs.star, fill: 1),
              ),
            ],
          ),
          // 2. 全名 + 复制名称 / 复制链接 / 浏览器打开
          Row(
            children: [
              Expanded(
                child: Text(
                  repo.fullName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyle.title3.of(context),
                ),
              ),
              IconButton(
                tooltip: DetailStrings.copyName,
                onPressed: () => copyToClipboard(context, repo.fullName),
                icon: const GlyphIcon(AppGlyphs.copy),
              ),
              IconButton(
                tooltip: DetailStrings.copyUrl,
                onPressed: () => copyToClipboard(context, repo.htmlUrl),
                icon: const GlyphIcon(AppGlyphs.copy),
              ),
              TextButton(
                onPressed: () => openExternalLink(context, repo.htmlUrl),
                child: const Text(DetailStrings.openInBrowser),
              ),
            ],
          ),
          // 3. 简介（译文 / 原文切换）
          SizedBox(
            height: 44,
            width: double.infinity,
            child: DescriptionRow(
              description: repo.description,
              showOriginal: showOriginalDescription,
              onToggle: onToggleDescription,
            ),
          ),
          // 4. topics（无 topics 时显示语言与许可证）+ 分支切换
          SizedBox(
            height: 36,
            child: Row(
              children: [
                Expanded(
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: EdgeInsets.zero,
                    children: [
                      if (repo.topics.isNotEmpty)
                        for (final topic in repo.topics.take(6))
                          _HeaderChip(label: topic, colorScheme: colorScheme),
                      if (repo.topics.isEmpty) ...[
                        if (repo.language.isNotEmpty)
                          _HeaderChip(label: repo.language, colorScheme: colorScheme),
                        _HeaderChip(
                          label: repo.license.isEmpty
                              ? DetailStrings.noLicense
                              : '${DetailStrings.license} ${repo.license.displayName}',
                          colorScheme: colorScheme,
                          muted: true,
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                BranchSwitcher(
                  owner: repo.ownerLogin,
                  repoName: repo.name,
                  branch: branch,
                ),
              ],
            ),
          ),
          // 5. 统计：Star / Watch / Fork / Open Issues
          Wrap(
            spacing: 16,
            runSpacing: 4,
            children: [
              _Stat(
                label: DetailStrings.star,
                value: formatCount(repo.stargazersCount),
                onTap: () => onStatTap(DetailTab.watchers),
              ),
              _Stat(
                label: DetailStrings.watchers,
                value: formatCount(repo.watchersCount),
                onTap: () => onStatTap(DetailTab.watchers),
              ),
              _Stat(label: DetailStrings.forks, value: formatCount(repo.forksCount)),
              _Stat(
                label: DetailStrings.issues,
                value: formatCount(repo.openIssuesCount),
                onTap: () => onStatTap(DetailTab.issues),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 统计项。
class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, this.onTap});

  final String label;
  final String value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final text = Text(
      '$label $value',
      style: AppTextStyle.footnote.of(context).copyWith(color: colorScheme.onSurfaceVariant),
    );
    if (onTap == null) {
      return text;
    }
    return PressRegion(
      onTap: onTap,
      shape: AppShape.xs,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: text,
      ),
    );
  }
}

/// 头部的小标签（topic / 语言 / 许可证）。
class _HeaderChip extends StatelessWidget {
  const _HeaderChip({
    required this.label,
    required this.colorScheme,
    this.muted = false,
  });

  final String label;
  final ColorScheme colorScheme;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.only(right: 6),
        child: TonalChip(
          label: label,
          color: muted
              ? colorScheme.surfaceContainerHighest
              : colorScheme.secondaryContainer,
          foregroundColor: muted
              ? colorScheme.onSurfaceVariant
              : colorScheme.onSecondaryContainer,
        ),
      ),
    );
  }
}
