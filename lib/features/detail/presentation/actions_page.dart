import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:ming_store/app/router/route_paths.dart';
import 'package:ming_store/core/network/github_models.dart';
import 'package:ming_store/features/detail/data/repo_list_providers.dart';
import 'package:ming_store/features/detail/l10n/detail_strings.dart';
import 'package:ming_store/features/detail/presentation/widgets/list_tiles.dart';
import 'package:ming_store/features/detail/presentation/widgets/paged_page.dart';

/// 工作流运行列表页（分页）。
class ActionsPage extends ConsumerWidget {
  const ActionsPage({super.key, required this.owner, required this.repo});

  final String owner;
  final String repo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = workflowRunsProvider(owner, repo, null);
    return PagedPage<WorkflowRun>(
      title: DetailStrings.workflowRuns,
      state: ref.watch(provider),
      onRetry: () => ref.invalidate(provider),
      onLoadMore: () => ref.read(provider.notifier).loadMore(),
      emptyMessage: DetailStrings.noRuns,
      itemBuilder: (context, run, index) => RunTile(
        key: ValueKey<String>('run-${run.id}'),
        run: run,
        onTap: () => context.push(RoutePaths.actionRunDetail(owner, repo, run.id)),
      ),
    );
  }
}
