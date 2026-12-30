import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart';

import 'package:ming_store/app/theme/app_glyphs.dart';
import 'package:ming_store/core/network/github_models.dart';
import 'package:ming_store/shared/utils/format_utils.dart';
import 'package:ming_store/shared/widgets/app_state_views.dart';
import 'package:ming_store/features/detail/data/repo_item_providers.dart';
import 'package:ming_store/features/detail/l10n/detail_strings.dart';
import 'package:ming_store/features/detail/presentation/widgets/list_tiles.dart';
import 'package:ming_store/features/detail/presentation/widgets/repo_scaffold.dart';

/// 工作流运行详情：运行信息（名称、状态、分支、事件、时间、时长、触发者）+ Jobs 列表。
class ActionRunDetailPage extends ConsumerWidget {
  const ActionRunDetailPage({
    super.key,
    required this.owner,
    required this.repo,
    required this.runId,
  });

  final String owner;
  final String repo;
  final int runId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final run = ref.watch(workflowRunProvider(owner, repo, runId));
    final jobs = ref.watch(workflowJobsProvider(owner, repo, runId));
    return RepoScaffold(
      title: DetailStrings.workflowRuns,
      body: CustomScrollView(
        slivers: [
          const SliverToBoxAdapter(child: PageTopInset()),
          ...switch (run) {
            AsyncError(:final error) => [
              SliverFillRemaining(
                hasScrollBody: false,
                child: ErrorView(
                  error: error,
                  onRetry: () => ref.invalidate(workflowRunProvider(owner, repo, runId)),
                ),
              ),
            ],
            AsyncData(:final value) => [
              SliverToBoxAdapter(child: _RunSummary(run: value)),
              const SliverToBoxAdapter(child: ListHeader(title: DetailStrings.jobs)),
              ...switch (jobs) {
                AsyncError(:final error) => [
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: ErrorView(
                      error: error,
                      onRetry: () => ref.invalidate(workflowJobsProvider(owner, repo, runId)),
                    ),
                  ),
                ],
                AsyncData(:final value) when value.isEmpty => [
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: const EmptyView(message: DetailStrings.noJobs),
                  ),
                ],
                AsyncData(:final value) => [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
                    sliver: SliverList.builder(
                      itemCount: value.length,
                      itemBuilder: (context, index) => _JobTile(
                        key: ValueKey<String>('job-${value[index].id}'),
                        job: value[index],
                      ),
                    ),
                  ),
                ],
                _ => [
                  SliverFillRemaining(hasScrollBody: false, child: const LoadingView()),
                ],
              },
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

/// 运行信息卡片。
class _RunSummary extends StatelessWidget {
  const _RunSummary({required this.run});

  final WorkflowRun run;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final duration = run.duration;
    final facts = <(String, String)>[
      (DetailStrings.branch, run.headBranch),
      (DetailStrings.triggerEvent, run.event),
      (DetailStrings.author, run.actor.login),
      (DetailStrings.duration, duration == null ? '-' : formatDuration(duration)),
      (DetailStrings.startedAt, formatRelativeTime(run.runStartedAt ?? run.createdAt)),
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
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
              Expanded(
                child: Text(
                  run.displayTitle.isNotEmpty ? run.displayTitle : run.name,
                  key: const ValueKey<String>('run-title'),
                  style: AppTextStyle.headline.of(context, emphasized: true),
                ),
              ),
              TonalChip(
                label: RunTile.statusLabel(run),
                color: run.isSuccess
                    ? colorScheme.primaryContainer
                    : run.isFailure
                    ? colorScheme.errorContainer
                    : colorScheme.surfaceContainerHighest,
                foregroundColor: run.isSuccess
                    ? colorScheme.onPrimaryContainer
                    : run.isFailure
                    ? colorScheme.onErrorContainer
                    : colorScheme.onSurfaceVariant,
              ),
            ],
          ),
          for (final (label, value) in facts)
            Text(
              '$label: $value',
              style: AppTextStyle.footnote.of(context).copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
        ],
      ),
      ),
    );
  }
}

/// Job 行：名称、状态、时长。
class _JobTile extends StatelessWidget {
  const _JobTile({super.key, required this.job});

  final WorkflowJob job;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final success = job.status == 'completed' && job.conclusion == 'success';
    final failure = job.status == 'completed' &&
        (job.conclusion == 'failure' || job.conclusion == 'timed_out');
    final duration = job.startedAt != null && job.completedAt != null
        ? job.completedAt!.difference(job.startedAt!)
        : null;
    return TileCard(
      child: ListRow(
        leading: job.status != 'completed'
            ? const ActivityIndicator(size: 20)
            : GlyphIcon(
                success ? AppGlyphs.check : AppGlyphs.close,
                color: success ? colorScheme.primary : colorScheme.error,
              ),
        title: Text(job.name, maxLines: 2, overflow: TextOverflow.ellipsis),
        subtitle: Text(
          [
            job.conclusion.isNotEmpty ? job.conclusion : job.status,
            if (duration != null) formatDuration(duration),
          ].join(' · '),
        ),
      ),
    );
  }
}
