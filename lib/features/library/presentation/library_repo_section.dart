import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import 'package:ming_store/app/theme/app_glyphs.dart';
import 'package:ming_store/core/database/library_models.dart';
import 'package:ming_store/core/download/apk_installer.dart';
import 'package:ming_store/core/download/download_manager.dart';
import 'package:ming_store/core/download/download_models.dart';
import 'package:ming_store/core/download/install_prompt.dart';
import 'package:ming_store/core/download/l10n/download_strings.dart';
import 'package:ming_store/core/download/update_checker.dart';
import 'package:ming_store/core/download/update_flow.dart';
import 'package:ming_store/core/error/app_exception.dart';
import 'package:ming_store/shared/utils/format_utils.dart';
import 'package:ming_store/features/library/l10n/library_strings.dart';

/// 同一仓库（owner/repo）下的已下载文件分组。
class LibraryRepoGroup {
  LibraryRepoGroup({required this.owner, required this.repo, required List<LibraryEntry> entries})
    : entries = List<LibraryEntry>.of(entries);

  final String owner;
  final String repo;

  /// 按下载时间倒序。
  final List<LibraryEntry> entries;

  /// 分组的本地版本：取最近一次下载所属的 Release tag。
  String get localTag => entries.first.releaseTag;

  /// 按仓库分组，组内按下载时间倒序，组间按最近下载时间倒序。
  static List<LibraryRepoGroup> groupOf(List<LibraryEntry> entries) {
    final sorted = List<LibraryEntry>.of(entries)
      ..sort((a, b) => b.downloadedAt.compareTo(a.downloadedAt));
    final groups = <String, LibraryRepoGroup>{};
    for (final entry in sorted) {
      final key = entry.fullName;
      final existing = groups[key];
      if (existing == null) {
        groups[key] = LibraryRepoGroup(owner: entry.owner, repo: entry.repo, entries: [entry]);
      } else {
        existing.entries.add(entry);
      }
    }
    return groups.values.toList(growable: false);
  }
}

/// 一个仓库的 Library 卡片：标题、本地版本、更新状态与文件列表。
class LibraryRepoSection extends ConsumerWidget {
  const LibraryRepoSection({super.key, required this.group, required this.onDelete});

  final LibraryRepoGroup group;

  /// 用户确认删除某个文件后执行。
  final void Function(LibraryEntry entry) onDelete;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      children: [
        ListHeader(
          title: '${group.owner}/${group.repo}',
          caption: '${LibraryStrings.localVersionOf(group.localTag)} · '
              '${LibraryStrings.fileCount(group.entries.length)}',
          trailing: LibraryUpdateBadge(group: group),
        ),
        generateGroup([
          for (final entry in group.entries)
            LibraryEntryRow(
              entry: entry,
              groupTag: group.localTag,
              onDelete: () => onDelete(entry),
            ),
        ]),
      ],
    );
  }
}

/// 文件行：名称、大小、下载时间、SHA-256 前缀与安装/打开/删除操作。
class LibraryEntryRow extends ConsumerWidget {
  const LibraryEntryRow({
    super.key,
    required this.entry,
    required this.groupTag,
    required this.onDelete,
  });

  final LibraryEntry entry;

  /// 分组的本地版本；文件来自其他版本时在副标题中单独标注。
  final String groupTag;
  final VoidCallback onDelete;

  /// 对应的下载任务若因哈希不匹配失败，说明磁盘上的文件不可信，禁止安装。
  bool _blockedByMismatch(DownloadManagerState state) {
    for (final task in state.tasks) {
      if (task.owner != entry.owner || task.repo != entry.repo) continue;
      if (task.fileName != entry.fileName || task.localPath != entry.localPath) continue;
      final mismatch =
          task.status == DownloadStatus.failed &&
          task.needsVerification &&
          !task.sha256Verified;
      if (mismatch) return true;
    }
    return false;
  }

  /// 行尾操作按钮的紧凑样式：只有文字、收紧内边距，点击区域保持 44×44。
  ///
  /// [ListRow] 最多把行尾以外剩余宽度的一半留给行尾：400 宽的手机上这一半约 138
  /// 逻辑像素（标题越长留给行尾的越少），而两个“图标 + 文字”的默认按钮约 165 逻辑像素，
  /// 会触发 RenderFlex 溢出。去掉图标并收紧内边距后两个按钮合计约 88 逻辑像素。
  static const ButtonStyle _actionStyle = ButtonStyle(
    padding: EdgeInsets.symmetric(horizontal: 6),
    minimumSize: Size(44, 44),
    tapTargetSize: TapTargetSize.shrinkWrap,
  );

  String _subtitle() {
    final sha = entry.sha256.length > 12 ? entry.sha256.substring(0, 12) : entry.sha256;
    final buffer = StringBuffer()
      ..write(formatBytes(entry.sizeBytes))
      ..write(' · ')
      ..write(formatRelativeTime(entry.downloadedAt))
      ..write(' · SHA-256 ')
      ..write(sha);
    if (entry.releaseTag.isNotEmpty && entry.releaseTag != groupTag) {
      buffer.write(' · ${entry.releaseTag}');
    }
    return buffer.toString();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colorScheme = Theme.of(context).colorScheme;
    final blocked = _blockedByMismatch(ref.watch(downloadManagerProvider));
    return DecorationListItem(
      leading: GlyphIcon(
        blocked
            ? AppGlyphs.warning
            : (entry.isApk ? AppGlyphs.verified : AppGlyphs.file),
        color: blocked ? colorScheme.destructive : colorScheme.primary,
      ),
      title: Text(entry.fileName),
      subtitle: Text(_subtitle()),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (entry.isApk)
            TextButton(
              onPressed: () => _install(context, ref, blocked),
              style: _actionStyle,
              child: const Text(LibraryStrings.install),
            )
          else
            TextButton(
              onPressed: () => _open(context, ref),
              style: _actionStyle,
              child: const Text(LibraryStrings.open),
            ),
          TextButton(
            onPressed: onDelete,
            style: _actionStyle,
            child: const Text(LibraryStrings.delete),
          ),
        ],
      ),
      onPressed: entry.isApk ? () => _install(context, ref, blocked) : () => _open(context, ref),
    );
  }

  Future<void> _install(BuildContext context, WidgetRef ref, bool blocked) async {
    if (blocked) {
      await showMessageDialog(
        context,
        title: DownloadStrings.installTitle,
        message: DownloadStrings.installUnverified,
      );
      return;
    }
    await promptInstallApk(
      context: context,
      ref: ref,
      fileName: entry.fileName,
      localPath: entry.localPath,
      verified: true,
    );
  }

  Future<void> _open(BuildContext context, WidgetRef ref) async {
    try {
      await ref.read(fileOpenerProvider).open(entry.localPath);
    } on AppException catch (error) {
      if (!context.mounted) return;
      await showMessageDialog(
        context,
        title: DownloadStrings.errorTitle,
        message: error.userMessage,
      );
    }
  }
}

/// 仓库的更新状态：检查中 / 有更新（带“更新”按钮）/ 已是最新 / 检查失败。
class LibraryUpdateBadge extends ConsumerWidget {
  const LibraryUpdateBadge({super.key, required this.group});

  final LibraryRepoGroup group;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colorScheme = Theme.of(context).colorScheme;
    final noteStyle = AppTextStyle.footnote.of(context).copyWith(
      color: colorScheme.onSurfaceVariant,
    );
    final result = ref.watch(updateCheckProvider(group.owner, group.repo, group.localTag));
    return result.when(
      loading: () => Text(LibraryStrings.checking, style: noteStyle),
      error: (error, stackTrace) => _retry(context, ref),
      data: (data) {
        if (data.error != null) return _retry(context, ref);
        final latest = data.latestRelease;
        if (data.hasUpdate && latest != null) {
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                LibraryStrings.updateOf(latest.tagName),
                style: AppTextStyle.footnote.of(context, emphasized: true).copyWith(
                  color: colorScheme.primary,
                ),
              ),
              TextButton.icon(
                onPressed: () => confirmAndUpdate(
                  ref: ref,
                  context: context,
                  owner: group.owner,
                  repo: group.repo,
                  currentTag: group.localTag,
                  latest: latest,
                  assets: latest.assets,
                ),
                icon: const GlyphIcon(AppGlyphs.refresh),
                label: const Text(LibraryStrings.update),
              ),
            ],
          );
        }
        return Text(LibraryStrings.upToDate, style: noteStyle);
      },
    );
  }

  Widget _retry(BuildContext context, WidgetRef ref) {
    return TextButton.icon(
      onPressed: () => ref.invalidate(
        updateCheckProvider(group.owner, group.repo, group.localTag),
      ),
      icon: const GlyphIcon(AppGlyphs.warning),
      label: const Text(LibraryStrings.checkFailed),
    );
  }
}
