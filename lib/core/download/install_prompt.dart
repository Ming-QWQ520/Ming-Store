import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart';

import 'package:ming_store/core/error/app_exception.dart';
import 'package:ming_store/core/download/apk_installer.dart';
import 'package:ming_store/core/download/l10n/download_strings.dart';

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
