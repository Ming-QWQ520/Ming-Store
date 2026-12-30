import 'dart:developer' as developer;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart';

import 'package:ming_store/core/database/library_models.dart';
import 'package:ming_store/core/database/library_repository.dart';
import 'package:ming_store/core/download/download_manager.dart';
import 'package:ming_store/core/download/install_prompt.dart';
import 'package:ming_store/core/download/release_checksums.dart';
import 'package:ming_store/core/download/update_checker.dart';
import 'package:ming_store/core/download/update_flow.dart';
import 'package:ming_store/core/network/github_models.dart';
import 'package:ming_store/shared/utils/format_utils.dart';
import 'package:ming_store/shared/widgets/app_state_views.dart';
import 'package:ming_store/features/detail/data/repo_detail_providers.dart';
import 'package:ming_store/features/detail/l10n/detail_strings.dart';

/// 详情页底部固定操作区：下载最新 Release；本地已有文件且远端有新版本时显示「更新」。
class DetailActionBar extends ConsumerWidget {
  const DetailActionBar({super.key, required this.owner, required this.repo});

  final String owner;
  final String repo;

  /// 操作区高度；页面通过 [PrismScaffold.footInset] 为正文预留空间。
  static const double height = 72;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = ref.watch(libraryEntriesProvider).value ?? const <LibraryEntry>[];
    final local = entries.where((entry) => entry.owner == owner && entry.repo == repo).firstOrNull;
    final localTag = local?.releaseTag ?? '';
    final update = local == null
        ? null
        : ref.watch(updateCheckProvider(owner, repo, localTag));
    final hasUpdate = update?.value?.hasUpdate ?? false;
    final release = ref.watch(latestReleaseProvider(owner, repo));
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: Row(
          spacing: 12,
          children: [
            if (hasUpdate)
              Expanded(
                child: OutlinedButton(
                  key: const ValueKey<String>('update-button'),
                  onPressed: () => confirmUpdate(context, ref, localTag: localTag),
                  child: Text(DetailStrings.update),
                ),
              ),
            Expanded(
              child: FilledButton(
                key: const ValueKey<String>('download-button'),
                onPressed: release.isLoading
                    ? null
                    : () => pickAndDownload(context, ref),
                child: Text(DetailStrings.download),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 下载最新 Release：弹出资产列表供选择，无 Release 时提示。
  Future<void> pickAndDownload(BuildContext context, WidgetRef ref) async {
    final ReleaseInfo? release;
    try {
      release = await ref.read(latestReleaseProvider(owner, repo).future);
    } on Object catch (error, stackTrace) {
      // 读取失败（网络 / 速率限制）时给出提示，不让异常冒泡成无反馈的点击。
      developer.log(
        '读取最新 Release 失败：$owner/$repo',
        name: 'detail',
        error: error,
        stackTrace: stackTrace,
      );
      if (context.mounted) {
        _showLoadFailure(context, DetailStrings.releaseLoadFailed, error);
      }
      return;
    }
    if (!context.mounted) {
      return;
    }
    if (release == null || release.assets.isEmpty) {
      await showMessageDialog(context, title: DetailStrings.release, message: DetailStrings.noRelease);
      return;
    }
    await pickAssetAndEnqueue(context, ref, owner: owner, repo: repo, release: release);
  }

  /// 更新流程（规范 5.5）：交给任务 B 的 [confirmAndUpdate] 弹窗确认并下载，
  /// 哈希校验与安装提示由下载管理器完成。
  Future<void> confirmUpdate(BuildContext context, WidgetRef ref, {required String localTag}) async {
    final UpdateCheckResult check;
    try {
      check = await ref.read(updateCheckProvider(owner, repo, localTag).future);
    } on Object catch (error, stackTrace) {
      developer.log(
        '检查更新失败：$owner/$repo',
        name: 'detail',
        error: error,
        stackTrace: stackTrace,
      );
      if (context.mounted) {
        _showLoadFailure(context, DetailStrings.updateCheckFailed, error);
      }
      return;
    }
    final release = check.latestRelease;
    if (release == null || !context.mounted) {
      return;
    }
    await confirmAndUpdate(
      ref: ref,
      context: context,
      owner: owner,
      repo: repo,
      currentTag: localTag,
      latest: release,
      assets: release.assets,
    );
  }

  /// 以横幅提示请求失败及用户可读的原因（速率限制附带剩余时间）。
  static void _showLoadFailure(BuildContext context, String title, Object error) {
    BannerHost.maybeOf(context)?.show(
      '$title：${ErrorView.messageOf(error)}',
      level: BannerLevel.error,
    );
  }
}

/// 弹出资产列表，用户选择后入队下载。
Future<void> pickAssetAndEnqueue(
  BuildContext context,
  WidgetRef ref, {
  required String owner,
  required String repo,
  required ReleaseInfo release,
}) async {
  final asset = await showReleasePicker(context, release);
  if (asset == null || !context.mounted) {
    return;
  }
  await enqueueReleaseAsset(
    context,
    ref,
    owner: owner,
    repo: repo,
    release: release,
    asset: asset,
  );
}

/// 最新 Release 的资产选择对话框；返回用户选择的资产，取消时为 null。
///
/// [showFloatingDialog] 只接受 [child]，因此用 [Builder] 取得对话框内部的 context。
Future<ReleaseAsset?> showReleasePicker(BuildContext context, ReleaseInfo release) {
  return showFloatingDialog<ReleaseAsset>(
    context: context,
    child: Builder(
      builder: (dialogContext) => AlertDialog(
        title: DetailStrings.chooseAsset,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final asset in release.assets)
              PressRegion(
                key: ValueKey<String>('release-asset-${asset.name}'),
                onTap: () => Navigator.of(dialogContext).pop(asset),
                shape: AppShape.sm,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: ListRow(
                    padding: EdgeInsets.zero,
                    title: Text(asset.name, maxLines: 2, overflow: TextOverflow.ellipsis),
                    subtitle: Text(
                      '${formatBytes(asset.size)} · ${DetailStrings.downloadsCount} ${formatCount(asset.downloadCount)}',
                    ),
                    trailing: asset.isApk
                        ? TonalChip(
                            label: 'APK',
                            color: Theme.of(dialogContext).colorScheme.primaryContainer,
                            foregroundColor: Theme.of(dialogContext).colorScheme.onPrimaryContainer,
                          )
                        : null,
                  ),
                ),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(DetailStrings.cancel),
          ),
        ],
      ),
    ),
  );
}

/// 下载资产：先读取 Release 提供的 SHA-256 作为预期校验值，再交给下载管理器入队。
Future<void> enqueueReleaseAsset(
  BuildContext context,
  WidgetRef ref, {
  required String owner,
  required String repo,
  required ReleaseInfo release,
  required ReleaseAsset asset,
}) async {
  String? expectedSha256;
  try {
    // 校验值 Provider 是 autoDispose 的，直接 ref.read 会在网络返回前被回收；
    // loadReleaseChecksums 会在等待期间保持监听。
    final checksums = await loadReleaseChecksums(ref.container, release);
    expectedSha256 = sha256ForAsset(checksums, asset.name);
  } on Object catch (error, stackTrace) {
    developer.log(
      '读取 Release 校验值失败：${release.tagName}',
      name: 'release',
      error: error,
      stackTrace: stackTrace,
    );
    if (context.mounted) {
      BannerHost.maybeOf(context)?.show(
        DetailStrings.checksumFailed,
        level: BannerLevel.warning,
      );
    }
  }
  await ref.read(downloadManagerProvider.notifier).enqueue(
    owner: owner,
    repo: repo,
    url: asset.downloadUrl,
    fileName: asset.name,
    releaseTag: release.tagName,
    isApk: asset.isApk,
    expectedSha256: expectedSha256,
  );
  if (context.mounted) {
    BannerHost.maybeOf(context)?.show(
      DetailStrings.downloadQueued,
      level: BannerLevel.success,
    );
  }
}
