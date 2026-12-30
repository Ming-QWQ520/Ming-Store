import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart';

import 'package:ming_store/core/network/github_models.dart';
import 'package:ming_store/core/download/download_manager.dart';
import 'package:ming_store/core/download/install_prompt.dart';
import 'package:ming_store/core/download/l10n/update_strings.dart';
import 'package:ming_store/core/download/release_checksums.dart';
import 'package:ming_store/core/download/update_confirm_dialog.dart';

/// 更新流程默认选中的资产：全部 APK。
bool defaultUpdateAssetPick(ReleaseAsset asset) => asset.isApk;

/// 规范 5.5 的更新流程：弹窗展示最新 tag 与变更说明 → 用户确认 → 下载。
///
/// 1. 从 [assets] 中按 [pick]（默认取 APK）选出要下载的文件；
/// 2. 弹窗展示本地版本、最新版本、变更说明与文件清单，等待用户确认；
/// 3. 确认后读取 [releaseChecksumsProvider] 得到每个文件的 `expectedSha256`，再入队下载。
///
/// 下载完成后的 SHA-256 校验与安装提示由下载管理器与下载页负责；
/// 哈希不匹配的文件会在下载页提供「重新下载 / 放弃」。
Future<void> confirmAndUpdate({
  required WidgetRef ref,
  required BuildContext context,
  required String owner,
  required String repo,
  required String currentTag,
  required ReleaseInfo latest,
  required List<ReleaseAsset> assets,
  bool Function(ReleaseAsset)? pick,
}) async {
  final picker = pick ?? defaultUpdateAssetPick;
  final selected = assets
      .where(picker)
      .where((asset) => asset.downloadUrl.isNotEmpty)
      .toList(growable: false);
  if (selected.isEmpty) {
    await showMessageDialog(
      context,
      title: UpdateStrings.noAssetsTitle,
      message: UpdateStrings.noAssetsMessage,
    );
    return;
  }
  // 对话框关闭后不再使用 ref：提前取得下载管理器与 Provider 容器
  final manager = ref.read(downloadManagerProvider.notifier);
  final container = ref.container;
  final confirmed = await showFloatingDialog<bool>(
    context: context,
    child: UpdateConfirmDialog(
      owner: owner,
      repo: repo,
      currentTag: currentTag,
      latest: latest,
      assets: selected,
    ),
  );
  if (confirmed != true) return;
  // 校验文件需要联网获取；autoDispose 的 Provider 在等待期间必须保持监听，
  // 否则会在请求返回前被回收（见 loadReleaseChecksums）
  final checksums = await loadReleaseChecksums(container, latest);
  for (final asset in selected) {
    await manager.enqueue(
      owner: owner,
      repo: repo,
      url: asset.downloadUrl,
      fileName: asset.name,
      releaseTag: latest.tagName,
      isApk: asset.isApk,
      expectedSha256: sha256ForAsset(checksums, asset.name),
    );
  }
}
