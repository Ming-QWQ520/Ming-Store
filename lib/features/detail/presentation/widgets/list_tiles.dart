import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import 'package:ming_store/app/theme/app_glyphs.dart';
import 'package:ming_store/core/network/github_models.dart';
import 'package:ming_store/shared/utils/format_utils.dart';
import 'package:ming_store/features/detail/l10n/detail_strings.dart';
import 'package:ming_store/features/detail/presentation/widgets/repo_scaffold.dart';

/// 提交行：短 SHA、标题、作者头像与用户名、时间。
class CommitTile extends StatelessWidget {
  const CommitTile({super.key, required this.commit, this.onTap});

  final GitHubCommit commit;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final caption = AppTextStyle.caption1.of(context).copyWith(
      color: colorScheme.onSurfaceVariant,
    );
    final author = commit.author;
    final authorName = author.login.isNotEmpty
        ? author.login
        : commit.commitAuthor.name;
    return TileCard(
      onTap: onTap,
      child: ListRow(
        leading: UserAvatar(url: author.avatarUrl, size: 36),
        title: Text(
          commit.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(
          '$authorName · ${formatRelativeTime(commit.date)}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: Text(commit.shortSha, style: caption.copyWith(fontFamily: 'monospace')),
    ));
  }
}

/// 议题 / 拉取请求行：状态点、标题、编号、标签、评论数。
class IssueTile extends StatelessWidget {
  const IssueTile({super.key, required this.issue, this.onTap});

  final GitHubIssue issue;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final caption = AppTextStyle.caption1.of(context).copyWith(
      color: colorScheme.onSurfaceVariant,
    );
    final labels = issue.labels.map((label) => label.name).join(', ');
    final subtitle = StringBuffer()
      ..write(DetailStrings.issueTitle(issue.number))
      ..write(' · ${formatRelativeTime(issue.createdAt)}');
    if (labels.isNotEmpty) {
      subtitle.write(' · $labels');
    }
    return TileCard(
      onTap: onTap,
      child: ListRow(
        leading: GlyphIcon(
          issue.isOpen ? AppGlyphs.check : AppGlyphs.close,
          color: issue.isOpen ? colorScheme.primary : colorScheme.error,
        ),
        title: Text(issue.title, maxLines: 2, overflow: TextOverflow.ellipsis),
        subtitle: Text(subtitle.toString(), maxLines: 1, overflow: TextOverflow.ellipsis),
        trailing: issue.commentsCount > 0
            ? Text('${issue.commentsCount}', style: caption)
            : null,
    ));
  }
}

/// 工作流运行行：状态、名称、分支、事件、时间、时长。
class RunTile extends StatelessWidget {
  const RunTile({super.key, required this.run, this.onTap});

  final WorkflowRun run;
  final VoidCallback? onTap;

  /// 运行状态的文案。
  static String statusLabel(WorkflowRun run) {
    if (run.isSuccess) {
      return DetailStrings.runStatusSuccess;
    }
    if (run.isFailure) {
      return DetailStrings.runStatusFailure;
    }
    if (!run.isCompleted) {
      return DetailStrings.runStatusRunning;
    }
    return switch (run.conclusion) {
      'cancelled' => DetailStrings.runStatusCancelled,
      'skipped' => DetailStrings.runStatusSkipped,
      _ => DetailStrings.runStatusPending,
    };
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final duration = run.duration;
    final subtitle = StringBuffer()
      ..write(run.headBranch)
      ..write(' · ${run.event}')
      ..write(' · ${formatRelativeTime(run.createdAt)}');
    if (duration != null) {
      subtitle.write(' · ${formatDuration(duration)}');
    }
    return TileCard(
      onTap: onTap,
      child: ListRow(
        leading: run.isRunning
            ? const ActivityIndicator(size: 20)
            : GlyphIcon(
                run.isSuccess ? AppGlyphs.check : AppGlyphs.close,
                color: run.isSuccess ? colorScheme.primary : colorScheme.error,
              ),
        title: Text(
          run.displayTitle.isNotEmpty ? run.displayTitle : run.name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(subtitle.toString(), maxLines: 2, overflow: TextOverflow.ellipsis),
        trailing: Text(
          statusLabel(run),
          style: AppTextStyle.caption1.of(context).copyWith(
            color: run.isSuccess
                ? colorScheme.primary
                : run.isFailure
                ? colorScheme.error
                : colorScheme.onSurfaceVariant,
          ),
        ),
    ));
  }

}

/// 列表条目卡片：统一的外观与按压反馈。
class TileCard extends StatelessWidget {
  const TileCard({super.key, required this.child, this.onTap});

  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Card(
        onPressed: onTap,
        inert: onTap == null,
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: child,
      ),
    );
  }
}
