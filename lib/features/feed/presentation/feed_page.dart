import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:prism_ui/prism_ui.dart';

import 'package:ming_store/app/router/route_paths.dart';
import 'package:ming_store/core/database/library_repository.dart';
import 'package:ming_store/core/network/github_api.dart';
import 'package:ming_store/core/network/github_models.dart';
import 'package:ming_store/shared/widgets/app_state_views.dart';
import 'package:ming_store/shared/widgets/dock_bottom_inset.dart';
import 'package:ming_store/shared/widgets/repo_card.dart';
import 'package:ming_store/features/detail/presentation/widgets/repo_scaffold.dart' show pageBar;
import 'package:ming_store/features/feed/data/feed_providers.dart';
import 'package:ming_store/features/feed/l10n/feed_strings.dart';
import 'package:ming_store/features/feed/presentation/language_colors.dart';
import 'package:ming_store/features/feed/presentation/widgets/infinite_scroll_listener.dart';
import 'package:ming_store/features/feed/presentation/widgets/load_more_footer.dart';

/// 首页信息流：排序 / 语言筛选 + 无限滚动卡片列表 + 下拉刷新。
class FeedPage extends ConsumerStatefulWidget {
  const FeedPage({super.key});

  @override
  ConsumerState<FeedPage> createState() => _FeedPageState();
}

class _FeedPageState extends ConsumerState<FeedPage> {
  final _controller = ScrollController();
  Object? _reportedError;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// 刷新失败但仍有旧数据时保留列表，只提示一次错误。
  void _reportRefreshError(AsyncValue<FeedState> feed) {
    final error = feed.error;
    if (error == null || !feed.hasValue || identical(error, _reportedError)) {
      return;
    }
    _reportedError = error;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      BannerHost.maybeOf(context)?.show(
        FeedStrings.refreshFailed,
        level: BannerLevel.error,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final feed = ref.watch(feedProvider);
    _reportRefreshError(feed);
    final downloaded = ref.watch(downloadedRepoNamesProvider);
    return PrismScaffold(
      bar: pageBar(builder: (_) => AppBar(title: Text(FeedStrings.title))),
      body: DockBottomInset(
        child: InfiniteScrollListener(
          onLoadMore: () => unawaited(ref.read(feedProvider.notifier).loadMore()),
          // 刷新（下拉 / 切换排序或语言）失败但已有数据时保留列表，只提示一次错误。
          child: feed.when(
            skipError: true,
            loading: () => const FeedSkeleton(),
            error: (error, _) => ErrorView(
              error: error,
              onRetry: () => unawaited(ref.read(feedProvider.notifier).refresh()),
            ),
            data: (state) => _buildList(state, downloaded),
          ),
        ),
      ),
    );
  }

  /// 卡片列表：排序 / 语言筛选 + 可下拉刷新的滚动视图。
  Widget _buildList(FeedState state, Set<String> downloaded) {
    // 悬浮栏叠在正文之上，首行高度要在外层 body 之内读取。
    return Builder(
      builder: (context) => RefreshScrollView(
        controller: _controller,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        semanticChildCount: state.items.length + 2,
        onRefresh: () => ref.read(feedProvider.notifier).refresh(),
        label: FeedStrings.refresh,
        refreshingLabel: FeedStrings.refreshing,
        sliver: SliverMainAxisGroup(
          slivers: [
            SliverToBoxAdapter(
              child: SizedBox(height: context.appBarInset + appBarContentGap),
            ),
            SliverToBoxAdapter(child: _buildSortControl(state)),
            SliverToBoxAdapter(child: _buildLanguageRow(state)),
            if (state.isEmpty && !ref.watch(feedProvider).isLoading)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: EmptyView(message: FeedStrings.empty),
              )
            else
              SliverList.builder(
                itemCount: state.items.length + 1,
                itemBuilder: (context, index) => index == state.items.length
                    ? LoadMoreFooter(
                        isLoadingMore: state.isLoadingMore,
                        hasMore: state.hasMore,
                        error: state.loadMoreError,
                        onLoadMore: () => unawaited(
                          ref.read(feedProvider.notifier).loadMore(),
                        ),
                        showEnd: state.items.isNotEmpty,
                      )
                    : _buildItem(context, state.items[index], downloaded),
              ),
            // 内容从悬浮导航栏下方滚过，末尾留出导航栏的高度。
            SliverToBoxAdapter(child: SizedBox(height: context.bottomInset)),
          ],
        ),
      ),
    );
  }

  Widget _buildItem(BuildContext context, GitHubRepo repo, Set<String> downloaded) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: RepoCard(
        repo: repo,
        badge: downloaded.contains(repo.fullName)
            ? DownloadedBadge(colorScheme: Theme.of(context).colorScheme)
            : null,
        onTap: () => context.push(RoutePaths.repo(repo.ownerLogin, repo.name)),
      ),
    );
  }

  Widget _buildSortControl(FeedState state) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: SegmentedControl<FeedSort>(
        segments: const [
          (FeedSort.stars, FeedStrings.sortStars),
          (FeedSort.updated, FeedStrings.sortUpdated),
          (FeedSort.created, FeedStrings.sortCreated),
        ],
        value: state.sort,
        onChanged: (sort) => ref.read(feedProvider.notifier).setSort(sort),
      ),
    );
  }

  Widget _buildLanguageRow(FeedState state) {
    return SizedBox(
      height: TonalButtonSize.section.button,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.only(right: 8),
        children: [
          for (final language in feedLanguages)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Chip(
                label: feedLanguageLabel(language),
                selected: language == state.language,
                onPressed: () => ref
                    .read(feedProvider.notifier)
                    .setLanguage(language),
              ),
            ),
        ],
      ),
    );
  }
}

/// 已下载仓库的 `owner/repo` 集合，用于卡片上的「已下载」标记。
final downloadedRepoNamesProvider = Provider<Set<String>>((ref) {
  final entries = ref.watch(libraryEntriesProvider).value;
  if (entries == null) {
    return const <String>{};
  }
  return entries.map((entry) => entry.fullName).toSet();
});

/// 「已下载」小标记。
class DownloadedBadge extends StatelessWidget {
  const DownloadedBadge({super.key, required this.colorScheme});

  final ColorScheme colorScheme;

  @override
  Widget build(BuildContext context) {
    return TonalChip(
      label: FeedStrings.downloaded,
      color: colorScheme.primaryContainer,
      foregroundColor: colorScheme.onPrimaryContainer,
    );
  }
}

/// 首屏加载骨架屏。
class FeedSkeleton extends StatelessWidget {
  const FeedSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: EdgeInsets.fromLTRB(16, context.appBarInset + appBarContentGap, 16, 16),
      children: const [
        _RepoCardSkeleton(),
        _RepoCardSkeleton(),
        _RepoCardSkeleton(),
      ],
    );
  }
}

class _RepoCardSkeleton extends StatelessWidget {
  const _RepoCardSkeleton();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        inert: true,
        padding: const EdgeInsets.all(16),
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: [
            Row(
              spacing: 12,
              children: [
                SkeletonPill(width: 40, height: 40),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 8,
                    children: [
                      SkeletonText(width: 160),
                      SkeletonText(width: 80),
                    ],
                  ),
                ),
              ],
            ),
            SkeletonText(width: double.infinity),
            SkeletonText(width: 240),
          ],
        ),
      ),
    );
  }
}
