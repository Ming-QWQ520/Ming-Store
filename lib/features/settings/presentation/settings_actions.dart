// TextInputType 由 services 提供；部分 Flutter 版本的 widgets.dart 也会导出它，
// 因此显式忽略可能出现的 unnecessary_import。
// ignore: unnecessary_import
import 'package:flutter/services.dart' show TextInputType;
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

import 'package:ming_store/shared/l10n/common_strings.dart';
import 'package:ming_store/shared/widgets/external_link.dart';

/// 在外部浏览器打开链接（失败时横幅提示）。
Future<void> openExternalUrl(BuildContext context, String url) =>
    openExternalLink(context, url);

/// 确认对话框；返回 true 表示用户确认。最后一个按钮为确认（危险操作时为红色）。
Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmText,
  bool destructive = false,
}) async {
  final result = await showFloatingDialog<bool>(
    context: context,
    child: Builder(
      builder: (dialogContext) => AlertDialog(
        title: title,
        destructive: destructive,
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text(CommonStrings.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(confirmText),
          ),
        ],
        child: Text(message),
      ),
    ),
  );
  return result ?? false;
}

/// 单行文本输入对话框（可用于敏感信息：模糊显示并关闭自动学习）。
Future<String?> showTextInputDialog(
  BuildContext context, {
  required String title,
  required String initialValue,
  required String hintText,
  bool obscureText = false,
}) {
  return showFloatingDialog<String>(
    context: context,
    child: InputDialog(
      title: title,
      value: initialValue,
      labelText: hintText,
      obscureText: obscureText,
      selectAll: true,
      keyboardType: obscureText
          ? TextInputType.visiblePassword
          : TextInputType.url,
    ),
  );
}

/// 显示一条成功横幅提示。
void showBanner(BuildContext context, String text, {BannerLevel level = BannerLevel.success}) {
  BannerHost.maybeOf(context)?.show(text, level: level);
}
