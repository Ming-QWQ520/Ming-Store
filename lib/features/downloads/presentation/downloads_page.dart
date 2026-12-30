import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart';

import 'package:ming_store/core/download/download_manager.dart';
import 'package:ming_store/core/download/download_models.dart';
import 'package:ming_store/core/download/install_prompt.dart';
import 'package:ming_store/shared/widgets/app_state_views.dart';
import 'package:ming_store/shared/widgets/dock_bottom_inset.dart';
import 'package:ming_store/features/downloads/l10n/downloads_strings.dart';
import 'package:ming_store/features/downloads/presentation/download_task_tile.dart';
import 'package:ming_store/features/downloads/presentation/downloads_summary.dart';
import 'package:ming_store/features/downloads/presentation/page_view_scope.dart';

/// 下载管理页：顶部汇总 + 任务列表，支持暂停/继续/取消/重试/安装。
class DownloadsPage extends ConsumerStatefulWidget {
  const DownloadsPage({super.key});

  @override
  ConsumerState<DownloadsPage> createState() => _DownloadsPageState();
}

class _DownloadsPageState extends ConsumerState<DownloadsPage> {
  final ValueNotifier<bool> _barLoading = ValueNotifier<bool>(false);

  @override
  void dispose() {
    _barLoading.dispose();
    super.dispose();
  }

  /// 刚下载完成且尚未提示过的 APK：按规范 5.5 弹出“是否立即安装”。
  void _promptInstallForCompleted(
    DownloadManagerState? previous,
    DownloadManagerState next,
  ) {
    final before = previous?.tasks ?? const <DownloadTaskInfo>[];
    for (final task in next.tasks) {
      if (!task.isApk || task.status != DownloadStatus.completed || task.installPrompted) {
        continue;
      }
      final wasCompleted = before.any(
        (old) => old.id == task.id && old.status == DownloadStatus.completed,
      );
      if (wasCompleted) continue;
      ref.read(downloadManagerProvider.notifier).markInstallPrompted(task.id);
      final path = task.localPath;
      if (path == null) continue;
      unawaited(
        promptInstallApk(
          context: context,
          ref: ref,
          fileName: task.fileName,
          localPath: path,
          verified: task.isVerified,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(downloadManagerProvider, _promptInstallForCompleted);
    final ready = ref.watch(downloadManagerReadyProvider);
    return PageViewScope(
      child: PrismScaffold(
        bar: ScaffoldBar(
          isCompact: false,
          listenable: Listenable.merge(const <Listenable>[]),
          loading: _barLoading,
          builder: (context) => AppBar(title: const Text(DownloadsStrings.title)),
        ),
        body: ready.when(
          loading: () => const LoadingView(),
          error: (error, _) => ErrorView(
            error: error,
            onRetry: () => ref.invalidate(downloadManagerReadyProvider),
          ),
          data: (_) => _buildBody(),
        ),
      ),
    );
  }

  Widget _buildBody() {
    return Consumer(
      builder: (context, ref, _) {
        final state = ref.watch(downloadManagerProvider);
        if (state.tasks.isEmpty) {
          return DockBottomInset(
            child: EmptyView(
              message: DownloadsStrings.emptyMessage,
            ),
          );
        }
        return DockBottomInset(
          child: SectionsView(
            children: [
              DownloadsSummary(state: state),
              const ListSectionGap(),
              for (final task in state.tasks) DownloadTaskTile(task: task),
            ],
          ),
        );
      },
    );
  }
}
