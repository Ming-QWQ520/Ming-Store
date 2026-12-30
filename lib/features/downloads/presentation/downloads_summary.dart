import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart';

import 'package:ming_store/core/download/download_manager.dart';
import 'package:ming_store/core/download/download_models.dart';
import 'package:ming_store/shared/utils/format_utils.dart';
import 'package:ming_store/features/downloads/l10n/downloads_strings.dart';

/// 下载页顶部的汇总卡片：总进度、已完成/总计、合计速度与全部暂停/继续/清除。
class DownloadsSummary extends ConsumerWidget {
  const DownloadsSummary({super.key, required this.state});

  final DownloadManagerState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colorScheme = Theme.of(context).colorScheme;
    final manager = ref.read(downloadManagerProvider.notifier);
    final hasPaused = state.tasks.any((t) => t.status == DownloadStatus.paused);
    final canClear = state.tasks.any(
      (t) =>
          t.status == DownloadStatus.completed ||
          t.status == DownloadStatus.cancelled,
    );
    return Card(
      inert: true,
      padding: const EdgeInsets.fromLTRB(16, 14, 12, 6),
      shape: AppShape.all(AppCorner.listGroup),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  DownloadsStrings.completedCount(state.completedCount, state.totalCount),
                  style: AppTextStyle.subheadline.of(context, emphasized: true),
                ),
              ),
              if (state.hasActiveTasks)
                Text(
                  formatSpeed(state.totalSpeed),
                  style: AppTextStyle.footnote.of(context).copyWith(
                    color: colorScheme.primary,
                  ),
                ),
            ],
          ),
          LinearProgressIndicator(value: state.overallProgress),
          Wrap(
            spacing: 4,
            children: [
              if (state.hasActiveTasks)
                TextButton(
                  onPressed: manager.pauseAll,
                  child: const Text(DownloadsStrings.pauseAll),
                ),
              if (hasPaused)
                TextButton(
                  onPressed: manager.resumeAll,
                  child: const Text(DownloadsStrings.resumeAll),
                ),
              if (canClear)
                TextButton(
                  onPressed: manager.clearCompleted,
                  child: const Text(DownloadsStrings.clearCompleted),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
