import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:prism_ui/prism_ui.dart';

import 'package:ming_store/app/router/route_paths.dart';
import 'package:ming_store/core/network/github_api.dart';
import 'package:ming_store/core/network/github_models.dart';
import 'package:ming_store/shared/widgets/app_state_views.dart';
import 'package:ming_store/shared/widgets/dock_bottom_inset.dart';
import 'package:ming_store/shared/widgets/repo_card.dart';
import 'package:ming_store/features/detail/presentation/widgets/repo_scaffold.dart' show pageBar;
import 'package:ming_store/features/feed/presentation/feed_page.dart';
import 'package:ming_store/features/feed/presentation/language_colors.dart';
import 'package:ming_store/features/feed/presentation/widgets/infinite_scroll_listener.dart';
import 'package:ming_store/features/feed/presentation/widgets/load_more_footer.dart';
import 'package:ming_store/features/search/data/search_providers.dart';
import 'package:ming_store/features/search/l10n/search_strings.dart';

/// 搜索页：关键词防抖 + 语言 / Star 范围 / 更新时间 / 排序筛选 + 分页结果。
class SearchPage extends ConsumerStatefulWidget {
  const SearchPage({super.key});

  @override
  ConsumerState<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends ConsumerState<SearchPage> {
  final _controller = ScrollController();
  final _textController = TextEditingController();
  SearchFilters _filters = const SearchFilters();

  @override
  void dispose() {
    _controller.dispose();
    _textController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final search = ref.watch(searchProvider);
    final downloaded = ref.watch(downloadedRepoNamesProvider);
    return PrismScaffold(
      bar: pageBar(
        builder: (_) => AppBar(
          title: SearchField(
            key: const Key('search-field'),
            controller: _textController,
            hintText: SearchStrings.hint,
            autocorrect: false,
            onChanged: (text) => ref.read(searchProvider.notifier).updateQuery(text),
            onSubmitted: () => ref.read(searchProvider.notifier).submit(),
          ),
        ),
      ),
      body: DockBottomInset(
        child: InfiniteScrollListener(
          onLoadMore: () => unawaited(ref.read(searchProvider.notifier).loadMore()),
          child: search.when(
            loading: () => const SearchSkeleton(),
            error: (error, _) => ErrorView(
              error: error,
              onRetry: () => unawaited(ref.read(searchProvider.notifier).refresh()),
            ),
            data: (state) => _buildResults(state, downloaded),
          ),
        ),
      ),
    );
  }

  /// 结果列表：筛选条件 + 结果卡片；未搜索或无结果时显示占位。
  Widget _buildResults(SearchState state, Set<String> downloaded) {
    // 悬浮栏叠在正文之上，首行高度要在外层 body 之内读取。
    return Builder(
      builder: (context) => RefreshScrollView(
        controller: _controller,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        semanticChildCount: state.items.length + 3,
        onRefresh: () => ref.read(searchProvider.notifier).refresh(),
        sliver: SliverMainAxisGroup(
          slivers: [
            SliverToBoxAdapter(
              child: SizedBox(height: context.appBarInset + appBarContentGap),
            ),
            SliverToBoxAdapter(child: _buildFilters(context)),
            const SliverToBoxAdapter(child: SizedBox(height: 12)),
            if (!state.hasSearched || state.isEmpty) ...[
              if (ref.watch(searchProvider).isLoading && !state.hasSearched)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(child: ActivityIndicator()),
                )
              else
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: EmptyView(
                    message: state.hasSearched ? SearchStrings.empty : SearchStrings.idle,
                  ),
                ),
            ] else
              SliverList.builder(
                itemCount: state.items.length + 1,
                itemBuilder: (context, index) => index == state.items.length
                    ? LoadMoreFooter(
                        isLoadingMore: state.isLoadingMore,
                        hasMore: state.hasMore,
                        error: state.loadMoreError,
                        onLoadMore: () => unawaited(
                          ref.read(searchProvider.notifier).loadMore(),
                        ),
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

  Widget _buildFilters(BuildContext context) {
    final caption = AppTextStyle.footnote.of(context).copyWith(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    final notifier = ref.read(searchProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 12,
      children: [
        Text(SearchStrings.languageLabel, style: caption),
        _LanguageFilter(
          value: _filters.language,
          onChanged: (language) {
            setState(() => _filters = _filters.copyWith(language: language, clearLanguage: language == null));
            notifier.setLanguage(language);
          },
        ),
        Text(SearchStrings.starsLabel, style: caption),
        SegmentedControl<StarRange>(
          segments: const [
            (StarRange.any, SearchStrings.starsAny),
            (StarRange.over100, SearchStrings.starsOver100),
            (StarRange.over1000, SearchStrings.starsOver1000),
            (StarRange.over5000, SearchStrings.starsOver5000),
          ],
          value: _filters.starRange,
          onChanged: (range) {
            setState(() => _filters = _filters.copyWith(starRange: range));
            notifier.setStarRange(range);
          },
        ),
        Text(SearchStrings.updatedLabel, style: caption),
        SegmentedControl<UpdatedWithin>(
          segments: const [
            (UpdatedWithin.any, SearchStrings.updatedAny),
            (UpdatedWithin.day, SearchStrings.updatedDay),
            (UpdatedWithin.week, SearchStrings.updatedWeek),
            (UpdatedWithin.month, SearchStrings.updatedMonth),
            (UpdatedWithin.year, SearchStrings.updatedYear),
          ],
          value: _filters.updatedWithin,
          onChanged: (within) {
            setState(() => _filters = _filters.copyWith(updatedWithin: within));
            notifier.setUpdatedWithin(within);
          },
        ),
        SegmentedControl<SearchSort>(
          segments: const [
            (SearchSort.bestMatch, SearchStrings.sortBestMatch),
            (SearchSort.stars, SearchStrings.sortStars),
            (SearchSort.forks, SearchStrings.sortForks),
            (SearchSort.updated, SearchStrings.sortUpdated),
          ],
          value: _filters.sort,
          onChanged: (sort) {
            setState(() => _filters = _filters.copyWith(sort: sort));
            notifier.setSort(sort);
          },
        ),
      ],
    );
  }
}

/// 语言筛选 Chip 行。
class _LanguageFilter extends StatelessWidget {
  const _LanguageFilter({required this.value, required this.onChanged});

  final String? value;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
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
                selected: language == value,
                onPressed: () => onChanged(language),
              ),
            ),
        ],
      ),
    );
  }
}

/// 搜索中的骨架屏。
class SearchSkeleton extends StatelessWidget {
  const SearchSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 16,
          children: const [
            SkeletonPill(width: double.infinity, height: 36),
            SkeletonPill(width: 240, height: 36),
            SkeletonPill(width: 180, height: 36),
          ],
        ),
      ),
    );
  }
}
