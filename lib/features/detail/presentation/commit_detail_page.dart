import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import 'package:ming_store/app/theme/app_glyphs.dart';
import 'package:ming_store/core/network/github_models.dart';
import 'package:ming_store/shared/utils/format_utils.dart';
import 'package:ming_store/shared/widgets/app_state_views.dart';
import 'package:ming_store/features/detail/data/repo_item_providers.dart';
import 'package:ming_store/features/detail/l10n/detail_strings.dart';
import 'package:ming_store/features/detail/presentation/widgets/diff_view.dart';
import 'package:ming_store/features/detail/presentation/widgets/repo_scaffold.dart';

/// 提交详情：提交信息、作者 / 提交者、统计、文件变更列表（可展开 diff）。
class CommitDetailPage extends ConsumerWidget {
  const CommitDetailPage({
    super.key,
    required this.owner,
    required this.repo,
    required this.sha,
  });

  final String owner;
  final String repo;
  final String sha;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = commitDetailProvider(owner, repo, sha);
    final detail = ref.watch(provider);
    return RepoScaffold(
      title: DetailStrings.commits,
      body: CustomScrollView(
        slivers: [
          const SliverToBoxAdapter(child: PageTopInset()),
          ...switch (detail) {
            AsyncError(:final error) => [
              SliverFillRemaining(
                hasScrollBody: false,
                child: ErrorView(
                  error: error,
                  onRetry: () => ref.invalidate(provider),
                ),
              ),
            ],
            AsyncData(:final value) => [
              SliverToBoxAdapter(child: _CommitSummary(detail: value)),
              const SliverToBoxAdapter(child: ListHeader(title: DetailStrings.changes)),
              if (value.files.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: const EmptyView(message: DetailStrings.noChanges),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
                  sliver: SliverList.builder(
                    itemCount: value.files.length,
                    itemBuilder: (context, index) => CommitFileCard(
                      key: ValueKey<String>('commit-file-${value.files[index].filename}'),
                      file: value.files[index],
                    ),
                  ),
                ),
            ],
            _ => [
              SliverFillRemaining(hasScrollBody: false, child: const LoadingView()),
            ],
          },
          SliverToBoxAdapter(child: SizedBox(height: context.bottomInset)),
        ],
      ),
    );
  }
}

/// 提交信息与统计。
class _CommitSummary extends StatelessWidget {
  const _CommitSummary({required this.detail});

  final CommitDetail detail;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final commit = detail.commit;
    final authorName = commit.author.login.isNotEmpty
        ? commit.author.login
        : commit.commitAuthor.name;
    final caption = AppTextStyle.footnote.of(context).copyWith(
      color: colorScheme.onSurfaceVariant,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Card(
        inert: true,
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            Text(
              commit.sha,
              key: const ValueKey<String>('commit-sha'),
              style: caption.copyWith(fontFamily: 'monospace'),
            ),
            Text(
              commit.title,
              key: const ValueKey<String>('commit-title'),
              style: AppTextStyle.headline.of(context, emphasized: true),
            ),
            if (commit.message.contains('\n'))
              Text(
                commit.message.substring(commit.title.length).trim(),
                style: AppTextStyle.footnote.of(context).copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            Row(
              spacing: 8,
              children: [
                UserAvatar(url: commit.author.avatarUrl, size: 24),
                Expanded(
                  child: Text(
                    '$authorName · ${formatRelativeTime(commit.date)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: caption,
                  ),
                ),
              ],
            ),
            Text(
              '${DetailStrings.committer}: ${commit.committer.login.isNotEmpty ? commit.committer.login : commit.commitCommitter.name}',
              style: caption,
            ),
            Wrap(
              spacing: 12,
              children: [
                Text(
                  '+${detail.statsAdditions}',
                  key: const ValueKey<String>('commit-additions'),
                  style: caption.copyWith(color: colorScheme.primary),
                ),
                Text(
                  '-${detail.statsDeletions}',
                  key: const ValueKey<String>('commit-deletions'),
                  style: caption.copyWith(color: colorScheme.error),
                ),
                Text(
                  '${DetailStrings.changes} ${detail.statsTotal}',
                  style: caption,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// 单个文件变更：摘要 + 可展开的 diff；二进制 / 过大文件只显示提示。
class CommitFileCard extends StatefulWidget {
  const CommitFileCard({super.key, required this.file});

  final CommitFile file;

  @override
  State<CommitFileCard> createState() => _CommitFileCardState();
}

class _CommitFileCardState extends State<CommitFileCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final file = widget.file;
    final lines = _expanded && file.patch.isNotEmpty ? parsePatch(file.patch) : const <DiffLine>[];
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Card(
        inert: true,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            PressRegion(
              key: ValueKey<String>('commit-file-toggle-${file.filename}'),
              onTap: file.patch.isEmpty ? null : () => setState(() => _expanded = !_expanded),
              shape: AppShape.xs,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    if (file.patch.isNotEmpty) ...[
                      GlyphIcon(_expanded ? AppGlyphs.chevronDown : AppGlyphs.chevronForward, size: 16),
                      const SizedBox(width: 6),
                    ],
                    Expanded(
                      child: CommitFileHeader(
                        filename: file.filename,
                        status: file.status,
                        additions: file.additions,
                        deletions: file.deletions,
                        hasPatch: file.patch.isNotEmpty,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (_expanded && lines.isNotEmpty)
              ClipRSuperellipse(
                borderRadius: AppRadius.sm,
                child: ColoredBox(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: DiffView(lines: lines),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
