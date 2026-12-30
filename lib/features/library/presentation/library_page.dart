import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import 'package:ming_store/app/theme/app_glyphs.dart';
import 'package:ming_store/core/database/library_models.dart';
import 'package:ming_store/core/database/library_repository.dart';
import 'package:ming_store/core/download/download_manager.dart';
import 'package:ming_store/core/download/download_models.dart';
import 'package:ming_store/core/download/install_prompt.dart';
import 'package:ming_store/core/download/l10n/download_strings.dart';
import 'package:ming_store/core/download/update_checker.dart';
import 'package:ming_store/shared/widgets/app_state_views.dart';
import 'package:ming_store/shared/widgets/dock_bottom_inset.dart';
import 'package:ming_store/features/downloads/presentation/page_view_scope.dart';
import 'package:ming_store/features/library/l10n/library_strings.dart';
import 'package:ming_store/features/library/presentation/library_repo_section.dart';

/// Library 页：按仓库分组展示已下载文件，支持安装、打开、删除与检查更新。
class LibraryPage extends ConsumerStatefulWidget {
  const LibraryPage({super.key});

  @override
  ConsumerState<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends ConsumerState<LibraryPage> {
  final ValueNotifier<bool> _barLoading = ValueNotifier<bool>(false);

  @override
  void dispose() {
    _barLoading.dispose();
    super.dispose();
  }

  /// 下载完成的 APK 同样在这里提示安装（用户可能正停留在 Library 页）。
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

  Future<void> _deleteEntry(LibraryEntry entry) async {
    final confirmed = await showFloatingDialog<bool>(
      context: context,
      child: Builder(
        builder: (dialogContext) => AlertDialog(
          title: LibraryStrings.deleteTitle,
          child: Text(LibraryStrings.deleteMessageOf(entry.fileName)),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text(LibraryStrings.cancel),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text(LibraryStrings.deleteConfirm),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !mounted) return;
    await ref.read(downloadManagerProvider.notifier).removeTasksForFile(
      owner: entry.owner,
      repo: entry.repo,
      fileName: entry.fileName,
    );
    try {
      final file = File(entry.localPath);
      if (await file.exists()) await file.delete();
    } on FileSystemException catch (error) {
      debugPrint('删除文件失败：${entry.localPath} $error');
      if (!mounted) return;
      await showMessageDialog(
        context,
        title: DownloadStrings.errorTitle,
        message: LibraryStrings.deleteFailed,
      );
      return;
    }
    await ref.read(libraryRepositoryProvider).deleteById(entry.id);
    ref.invalidate(libraryEntriesProvider);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(downloadManagerProvider, _promptInstallForCompleted);
    final entries = ref.watch(libraryEntriesProvider);
    return PageViewScope(
      child: PrismScaffold(
        bar: ScaffoldBar(
          isCompact: false,
          listenable: Listenable.merge(const <Listenable>[]),
          loading: _barLoading,
          builder: (context) => AppBar(
            title: const Text(LibraryStrings.title),
            actions: [
              TextButton.icon(
                onPressed: () => ref.invalidate(updateCheckProvider),
                icon: const GlyphIcon(AppGlyphs.refresh),
                label: const Text(LibraryStrings.checkAllUpdates),
              ),
            ],
          ),
        ),
        body: entries.when(
          loading: () => const LoadingView(),
          error: (error, _) => ErrorView(
            error: error,
            onRetry: () => ref.invalidate(libraryEntriesProvider),
          ),
          data: (items) => _buildBody(items),
        ),
      ),
    );
  }

  Widget _buildBody(List<LibraryEntry> entries) {
    if (entries.isEmpty) {
      return DockBottomInset(child: EmptyView(message: LibraryStrings.emptyMessage));
    }
    final groups = LibraryRepoGroup.groupOf(entries);
    return DockBottomInset(
      child: SectionsView(
        children: [
          for (final group in groups) LibraryRepoSection(group: group, onDelete: _deleteEntry),
        ],
      ),
    );
  }
}
