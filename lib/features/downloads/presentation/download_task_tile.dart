import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import 'package:ming_store/app/theme/app_glyphs.dart';
import 'package:ming_store/core/download/apk_installer.dart';
import 'package:ming_store/core/download/download_manager.dart';
import 'package:ming_store/core/download/download_models.dart';
import 'package:ming_store/core/download/install_prompt.dart';
import 'package:ming_store/core/download/l10n/download_strings.dart';
import 'package:ming_store/core/error/app_exception.dart';
import 'package:ming_store/shared/utils/format_utils.dart';
import 'package:ming_store/features/downloads/l10n/downloads_strings.dart';

/// 单个下载任务的卡片：文件名、来源、进度、速度、状态与操作按钮。
class DownloadTaskTile extends ConsumerWidget {
  const DownloadTaskTile({super.key, required this.task});

  final DownloadTaskInfo task;

  /// 是否为哈希不匹配导致的失败（需要提供「重新下载 / 放弃」）。
  bool get hashMismatch =>
      task.status == DownloadStatus.failed &&
      task.needsVerification &&
      task.sha256 != null &&
      !task.sha256Verified;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colorScheme = Theme.of(context).colorScheme;
    final statusColor = _statusColor(colorScheme);
    final captionStyle = AppTextStyle.footnote.of(context).copyWith(
      color: colorScheme.onSurfaceVariant,
    );
    final statusStyle = AppTextStyle.footnote.of(context, emphasized: true).copyWith(
      color: statusColor,
    );
    return Card(
      inert: true,
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 6),
      shape: AppShape.all(AppCorner.listGroup),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 6,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 10,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 1),
                child: GlyphIcon(_statusGlyph(), color: statusColor),
              ),
              Expanded(
                child: Text(
                  task.fileName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyle.subheadline.of(context, emphasized: true),
                ),
              ),
              Text('${task.percent}%', style: statusStyle),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(left: 34),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 6,
              children: [
                Text(_sourceLine(), style: captionStyle, maxLines: 1, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 4),
                LinearProgressIndicator(value: _progressValue),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Expanded(child: Text(_bytesLine(), style: captionStyle)),
                    if (task.status == DownloadStatus.running)
                      Text(formatSpeed(task.speedBytesPerSecond), style: captionStyle),
                  ],
                ),
                Text(_statusLine(), style: statusStyle, maxLines: 2, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
          _buildActions(context, ref),
        ],
      ),
    );
  }

  Glyph _statusGlyph() => switch (task.status) {
    DownloadStatus.queued || DownloadStatus.running => AppGlyphs.download,
    DownloadStatus.paused => AppGlyphs.pause,
    DownloadStatus.verifying => AppGlyphs.verified,
    DownloadStatus.completed => AppGlyphs.checkCircle,
    DownloadStatus.failed => hashMismatch ? AppGlyphs.warning : AppGlyphs.error,
    DownloadStatus.cancelled => AppGlyphs.close,
  };

  double? get _progressValue {
    if (task.status == DownloadStatus.completed || task.status == DownloadStatus.verifying) {
      return 1;
    }
    if (task.totalBytes <= 0 && task.status != DownloadStatus.paused) return null;
    return task.progress.clamp(0.0, 1.0).toDouble();
  }

  String _sourceLine() {
    final repo = task.owner.isEmpty ? '' : '${task.owner}/${task.repo}';
    final tag = task.releaseTag.isEmpty ? '' : ' · ${task.releaseTag}';
    return '$repo$tag';
  }

  String _bytesLine() {
    final downloaded = formatBytes(task.downloadedBytes);
    if (task.totalBytes <= 0) return DownloadsStrings.bytesWithoutTotal(downloaded);
    return DownloadsStrings.bytes(downloaded, formatBytes(task.totalBytes));
  }

  String _statusLine() {
    if (hashMismatch) return DownloadsStrings.unverified;
    if (task.error != null) return task.error!;
    if (task.status == DownloadStatus.completed) {
      return task.needsVerification
          ? DownloadsStrings.verified
          : DownloadsStrings.noChecksum;
    }
    return task.status.label;
  }

  Color _statusColor(ColorScheme colorScheme) {
    if (hashMismatch || task.status == DownloadStatus.failed) return colorScheme.destructive;
    if (task.status == DownloadStatus.completed) return colorScheme.success;
    return colorScheme.primary;
  }

  Widget _buildActions(BuildContext context, WidgetRef ref) {
    final manager = ref.read(downloadManagerProvider.notifier);
    final id = task.id;
    final buttons = <Widget>[];
    switch (task.status) {
      case DownloadStatus.queued:
      case DownloadStatus.running:
        buttons.add(_action(DownloadsStrings.pause, AppGlyphs.pause, () => manager.pause(id)));
        buttons.add(_action(DownloadsStrings.cancel, AppGlyphs.close, () => manager.cancel(id)));
      case DownloadStatus.paused:
        buttons.add(_action(DownloadsStrings.resume, AppGlyphs.play, () => manager.resume(id)));
        buttons.add(_action(DownloadsStrings.cancel, AppGlyphs.close, () => manager.cancel(id)));
      case DownloadStatus.failed:
        if (hashMismatch) {
          buttons.add(_action(DownloadsStrings.redownload, AppGlyphs.refresh, () => manager.retry(id)));
          buttons.add(
            _action(DownloadsStrings.discard, AppGlyphs.delete, () => _confirmDiscard(context, manager)),
          );
        } else {
          buttons.add(_action(DownloadsStrings.retry, AppGlyphs.refresh, () => manager.retry(id)));
          buttons.add(
            _action(DownloadsStrings.remove, AppGlyphs.delete, () => _confirmDiscard(context, manager)),
          );
        }
      case DownloadStatus.cancelled:
        buttons.add(_action(DownloadsStrings.retry, AppGlyphs.refresh, () => manager.retry(id)));
        buttons.add(
          _action(DownloadsStrings.remove, AppGlyphs.delete, () => _confirmDiscard(context, manager)),
        );
      case DownloadStatus.completed:
        if (task.isApk && task.isVerified) {
          buttons.add(_action(DownloadsStrings.install, AppGlyphs.verified, () => _install(context, ref)));
        } else if (!task.isApk) {
          buttons.add(_action(DownloadsStrings.openFile, AppGlyphs.openExternal, () => _openFile(context, ref)));
        }
      case DownloadStatus.verifying:
        break;
    }
    if (buttons.isEmpty) return const SizedBox.shrink();
    return Wrap(spacing: 4, children: buttons);
  }

  Widget _action(String label, Glyph glyph, VoidCallback onPressed) {
    return TextButton.icon(
      onPressed: onPressed,
      icon: GlyphIcon(glyph),
      label: Text(label),
    );
  }

  Future<void> _install(BuildContext context, WidgetRef ref) async {
    final manager = ref.read(downloadManagerProvider.notifier);
    await manager.markInstallPrompted(task.id);
    if (!context.mounted) return;
    final path = task.localPath;
    if (path == null) return;
    await promptInstallApk(
      context: context,
      ref: ref,
      fileName: task.fileName,
      localPath: path,
      verified: task.isVerified,
    );
  }

  Future<void> _openFile(BuildContext context, WidgetRef ref) async {
    final path = task.localPath;
    if (path == null) return;
    try {
      await ref.read(fileOpenerProvider).open(path);
    } on AppException catch (error) {
      if (!context.mounted) return;
      unawaited(
        showMessageDialog(context, title: DownloadStrings.errorTitle, message: error.userMessage),
      );
    }
  }

  Future<void> _confirmDiscard(BuildContext context, DownloadManager manager) async {
    final confirmed = await showFloatingDialog<bool>(
      context: context,
      child: Builder(
        builder: (dialogContext) => AlertDialog(
          title: DownloadsStrings.discardTitle,
          child: const Text(DownloadsStrings.discardMessage),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text(DownloadsStrings.cancel),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text(DownloadsStrings.confirmDiscard),
            ),
          ],
        ),
      ),
    );
    if (confirmed == true) await manager.discard(task.id);
  }
}
