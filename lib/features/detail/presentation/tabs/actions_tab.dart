import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:prism_ui/prism_ui.dart';

import 'package:ming_store/app/router/route_paths.dart';
import 'package:ming_store/core/network/github_models.dart';
import 'package:ming_store/features/detail/data/repo_list_providers.dart';
import 'package:ming_store/features/detail/l10n/detail_strings.dart';
import 'package:ming_store/features/detail/presentation/widgets/list_tiles.dart';
import 'package:ming_store/features/detail/presentation/widgets/paged_page.dart';

/// 操作 Tab：最近的工作流运行，点击查看 run 详情。
class ActionsTab extends ConsumerWidget {
  const ActionsTab({
    super.key,
    required this.owner,
    required this.repo,
    required this.onViewAll,
  });

  final String owner;
  final String repo;
  final VoidCallback onViewAll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = workflowRunsProvider(owner, repo, null);
    return PagedBody<WorkflowRun>(
      controller: PrimaryScrollController.maybeOf(context),
      addTopPadding: false,
      state: ref.watch(provider),
      onRetry: () => ref.invalidate(provider),
      onLoadMore: () => ref.read(provider.notifier).loadMore(),
      emptyMessage: DetailStrings.noRuns,
      header: Align(
        alignment: AlignmentDirectional.centerEnd,
        child: TextButton(onPressed: onViewAll, child: Text(DetailStrings.viewAllRuns)),
      ),
      itemBuilder: (context, run, index) => RunTile(
        key: ValueKey<String>('run-${run.id}'),
        run: run,
        onTap: () => context.push(RoutePaths.actionRunDetail(owner, repo, run.id)),
      ),
    );
  }
}
