import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:ming_store/shared/l10n/common_strings.dart';

/// 在外部浏览器打开链接。
///
/// 平台通道不可用（如测试环境）或系统拒绝时，用横幅提示而不是让异常冒泡。
Future<void> openExternalLink(BuildContext context, String url) async {
  final uri = Uri.tryParse(url);
  if (uri == null || !uri.hasScheme) return;
  void warn() {
    if (!context.mounted) return;
    BannerHost.maybeOf(context)?.show(
      CommonStrings.openLinkFailed,
      level: BannerLevel.warning,
    );
  }

  try {
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched) warn();
  } on Exception catch (error, stackTrace) {
    debugPrint('打开链接失败: $error\n$stackTrace');
    warn();
  } on UnsupportedError catch (error) {
    // 测试环境或缺少平台实现时平台接口会抛出 UnsupportedError。
    debugPrint('打开链接失败: $error');
    warn();
  }
}
