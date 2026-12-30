import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import 'package:ming_store/app/theme/app_glyphs.dart';
import 'package:ming_store/core/network/github_models.dart';
import 'package:ming_store/shared/utils/format_utils.dart';
import 'package:ming_store/shared/widgets/app_state_views.dart';
import 'package:ming_store/shared/widgets/external_link.dart';
import 'package:ming_store/shared/widgets/markdown_view.dart';
import 'package:ming_store/features/feed/presentation/widgets/infinite_scroll_listener.dart';
import 'package:ming_store/features/detail/data/repo_item_providers.dart';
import 'package:ming_store/features/detail/data/repo_list_providers.dart';
import 'package:ming_store/features/detail/l10n/detail_strings.dart';
import 'package:ming_store/features/detail/presentation/widgets/diff_view.dart';
import 'package:ming_store/features/detail/presentation/widgets/paged_page.dart';
import 'package:ming_store/features/detail/presentation/widgets/repo_scaffold.dart';

/// 议题 / 拉取请求详情主体：标题与状态、作者、标签、正文（Markdown）、
/// 拉取请求的变更文件、评论列表（分页）。
class IssueDetailView extends ConsumerWidget {
  const IssueDetailView({
    super.key,
    required this.owner,
    required this.repo,
    required this.number,
    required this.isPull,
  });

  final String owner;
  final String repo;
  final int number;
  final bool isPull;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = isPull
        ? ref.watch(pullProvider(owner, repo, number))
        : ref.watch(issueProvider(owner, repo, number));
    final comments = ref.watch(issueCommentsProvider(owner, repo, number));
    final files = isPull ? ref.watch(pullFilesProvider(owner, repo, number)) : null;
    final commentsProvider = issueCommentsProvider(owner, repo, number);
    return InfiniteScrollListener(
      onLoadMore: () => ref.read(commentsProvider.notifier).loadMore(),
      child: CustomScrollView(
        controller: PrimaryScrollController.maybeOf(context),
        slivers: [
          const SliverToBoxAdapter(child: PageTopInset()),
          ...switch (detail) {
            AsyncError(:final error) => [
              SliverFillRemaining(
                hasScrollBody: false,
                child: ErrorView(
                  error: error,
                  onRetry: () => ref.invalidate(
                    isPull ? pullProvider(owner, repo, number) : issueProvider(owner, repo, number),
                  ),
                ),
              ),
            ],
            AsyncData(:final value) => [
              SliverToBoxAdapter(child: IssueHeader(issue: value, isPull: isPull)),
              SliverToBoxAdapter(
                key: const ValueKey<String>('issue-body'),
                child: value.body.trim().isEmpty
                    ? const EmptyView(message: DetailStrings.noDescription)
                    : Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                        child: MarkdownView(
                          data: value.body,
                          owner: owner,
                          repo: repo,
                        ),
                      ),
              ),
              if (isPull) ..._filesSlivers(context, ref, files),
              const SliverToBoxAdapter(child: ListHeader(title: DetailStrings.comments)),
            ],
            _ => [
              SliverFillRemaining(hasScrollBody: false, child: const LoadingView()),
            ],
          },
          ...pagedSlivers<GitHubComment>(
            context: context,
            state: comments,
            onRetry: () => ref.invalidate(commentsProvider),
            onLoadMore: () => ref.read(commentsProvider.notifier).loadMore(),
            emptyMessage: DetailStrings.noComments,
            itemBuilder: (context, comment, index) => CommentTile(
              key: ValueKey<String>('comment-${comment.id}'),
              comment: comment,
              owner: owner,
              repo: repo,
            ),
          ),
          SliverToBoxAdapter(child: SizedBox(height: context.bottomInset)),
        ],
      ),
    );
  }

  List<Widget> _filesSlivers(
    BuildContext context,
    WidgetRef ref,
    AsyncValue<PagedState<PullRequestFile>>? files,
  ) {
    if (files == null) {
      return const [];
    }
    final provider = pullFilesProvider(owner, repo, number);
    return [
      const SliverToBoxAdapter(child: ListHeader(title: DetailStrings.changedFiles)),
      ...pagedSlivers<PullRequestFile>(
        context: context,
        state: files,
        onRetry: () => ref.invalidate(provider),
        onLoadMore: () => ref.read(provider.notifier).loadMore(),
        emptyMessage: DetailStrings.noChanges,
        itemBuilder: (context, file, index) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Card(
            onPressed: () => openExternalLink(context, file.blobUrl),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: ListRow(
              padding: EdgeInsets.zero,
              leading: GlyphIcon(
                file.status == 'removed' ? AppGlyphs.close : AppGlyphs.check,
                color: file.status == 'removed'
                    ? Theme.of(context).colorScheme.error
                    : Theme.of(context).colorScheme.primary,
              ),
              title: Text(
                file.filename,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyle.subheadline.of(context),
              ),
              subtitle: Text(
                '${changeStatusLabel(file.status)} · +${file.additions} -${file.deletions}',
                style: AppTextStyle.caption1.of(context).copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
        ),
      ),
    ];
  }
}

/// 议题头部：状态、标题、作者与时间、标签。
class IssueHeader extends StatelessWidget {
  const IssueHeader({super.key, required this.issue, required this.isPull});

  final GitHubIssue issue;
  final bool isPull;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final caption = AppTextStyle.footnote.of(context).copyWith(
      color: colorScheme.onSurfaceVariant,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          Text(
            '${isPull ? DetailStrings.pullNumber : DetailStrings.issueNumber} '
            '${DetailStrings.issueTitle(issue.number)}',
            style: caption,
          ),
          Text(
            issue.title,
            key: const ValueKey<String>('issue-title'),
            style: AppTextStyle.title2.of(context),
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              TonalChip(
                key: const ValueKey<String>('issue-state'),
                label: issue.isOpen ? DetailStrings.open : DetailStrings.closed,
                color: issue.isOpen
                    ? colorScheme.primaryContainer
                    : colorScheme.errorContainer,
                foregroundColor: issue.isOpen
                    ? colorScheme.onPrimaryContainer
                    : colorScheme.onErrorContainer,
              ),
              UserAvatar(url: issue.user.avatarUrl, size: 24),
              Text(
                '${issue.user.login} · ${formatRelativeTime(issue.createdAt)}',
                style: caption,
              ),
              for (final label in issue.labels)
                TonalChip(
                  label: label.name,
                  color: colorScheme.secondaryContainer,
                  foregroundColor: colorScheme.onSecondaryContainer,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 评论：头像、用户名、时间、正文（Markdown）。
class CommentTile extends StatelessWidget {
  const CommentTile({
    super.key,
    required this.comment,
    this.owner,
    this.repo,
    this.ref,
  });

  final GitHubComment comment;

  /// 用于解析正文中的相对链接与图片。
  final String? owner;
  final String? repo;
  final String? ref;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Card(
        inert: true,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            Row(
              spacing: 8,
              children: [
                UserAvatar(url: comment.user.avatarUrl, size: 24),
                Expanded(
                  child: Text(
                    '${comment.user.login} · ${formatRelativeTime(comment.createdAt)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyle.footnote.of(context).copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
            MarkdownView(data: comment.body, owner: owner, repo: repo, ref: ref),
          ],
        ),
      ),
    );
  }
}
