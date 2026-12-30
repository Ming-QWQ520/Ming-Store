import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart';

import 'package:ming_store/core/download/apk_installer.dart';
import 'package:ming_store/core/download/download_manager.dart';
import 'package:ming_store/core/download/download_models.dart';
import 'package:ming_store/core/download/l10n/download_strings.dart';
import 'package:ming_store/core/error/app_exception.dart';

/// 弹出带单个按钮的提示框。
Future<void> showMessageDialog(
  BuildContext context, {
  required String title,
  required String message,
}) {
  return showFloatingDialog<void>(
    context: context,
    child: Builder(
      builder: (dialogContext) => AlertDialog(
        title: title,
        child: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text(DownloadStrings.okButton),
          ),
        ],
      ),
    ),
  );
}

/// 规范 5.5 第 5 步：哈希验证通过后提示用户是否立即安装。
///
/// 返回 true 表示用户同意并已成功拉起系统安装器；拒绝时文件保留在 Library 中，
/// 用户稍后可以手动安装。`verified` 为 false（校验未通过）的文件绝不会进入安装流程。
Future<bool> promptInstallApk({
  required BuildContext context,
  required WidgetRef ref,
  required String fileName,
  required String localPath,
  required bool verified,
}) async {
  if (!verified) {
    await showMessageDialog(
      context,
      title: DownloadStrings.installTitle,
      message: DownloadStrings.installUnverified,
    );
    return false;
  }
  final confirmed = await showFloatingDialog<bool>(
    context: context,
    child: Builder(
      builder: (dialogContext) => AlertDialog(
        title: DownloadStrings.installTitle,
        child: Text(DownloadStrings.installMessage.replaceFirst('{fileName}', fileName)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text(DownloadStrings.laterButton),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text(DownloadStrings.installButton),
          ),
        ],
      ),
    ),
  );
  if (confirmed != true || !context.mounted) return false;
  try {
    await ref.read(apkInstallerProvider).install(localPath);
    return true;
  } on AppException catch (error) {
    if (!context.mounted) return false;
    await showMessageDialog(
      context,
      title: DownloadStrings.errorTitle,
      message: error.userMessage,
    );
    return false;
  }
}

/// 下载状态变化时，为刚完成且尚未提示过的 APK 弹出安装确认（规范 5.5 第 5 步）。
///
/// 下载页与 Library 页都监听下载状态；通过 [DownloadManager.claimInstallPrompt] 保证
/// 只有一处弹窗，否则两个页面同时存活（底部导航的 IndexedStack）时会连弹两个确认框。
void promptInstallForCompleted({
  required WidgetRef ref,
  required BuildContext context,
  required DownloadManagerState? previous,
  required DownloadManagerState next,
}) {
  final before = previous?.tasks ?? const <DownloadTaskInfo>[];
  final manager = ref.read(downloadManagerProvider.notifier);
  for (final task in next.tasks) {
    if (!task.isApk || task.status != DownloadStatus.completed || task.installPrompted) {
      continue;
    }
    final wasCompleted = before.any(
      (old) => old.id == task.id && old.status == DownloadStatus.completed,
    );
    if (wasCompleted) continue;
    if (!manager.claimInstallPrompt(task.id)) continue;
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
