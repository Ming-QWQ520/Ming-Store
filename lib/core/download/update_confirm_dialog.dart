import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart';

import 'package:ming_store/shared/utils/format_utils.dart';
import 'package:ming_store/core/network/github_models.dart';
import 'package:ming_store/core/download/l10n/update_strings.dart';

/// 更新确认对话框的内容。
class UpdateConfirmContent extends StatelessWidget {
  const UpdateConfirmContent({
    super.key,
    required this.owner,
    required this.repo,
    required this.currentTag,
    required this.latest,
    required this.assets,
  });

  final String owner;
  final String repo;
  final String currentTag;
  final ReleaseInfo latest;
  final List<ReleaseAsset> assets;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final noteStyle = AppTextStyle.footnote.of(context).copyWith(
      color: colorScheme.onSurfaceVariant,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 6,
      children: [
        Text('$owner/$repo', style: AppTextStyle.subheadline.of(context, emphasized: true)),
        Text(
          UpdateStrings.versionLine
              .replaceFirst('{current}', currentTag)
              .replaceFirst('{latest}', latest.tagName),
          style: noteStyle,
        ),
        if (latest.name.isNotEmpty) Text(latest.name, style: noteStyle),
        if (latest.body.trim().isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            latest.body.trim(),
            style: AppTextStyle.footnote.of(context),
            maxLines: 12,
            overflow: TextOverflow.ellipsis,
          ),
        ],
        const SizedBox(height: 10),
        Text(UpdateStrings.assetsTitle, style: noteStyle),
        for (final asset in assets)
          Text(
            '${asset.name} · ${formatBytes(asset.size)}',
            style: AppTextStyle.footnote.of(context),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        const SizedBox(height: 6),
        Text(UpdateStrings.checksumNote, style: noteStyle),
      ],
    );
  }
}

/// 更新确认对话框。
class UpdateConfirmDialog extends StatelessWidget {
  const UpdateConfirmDialog({
    super.key,
    required this.owner,
    required this.repo,
    required this.currentTag,
    required this.latest,
    required this.assets,
  });

  final String owner;
  final String repo;
  final String currentTag;
  final ReleaseInfo latest;
  final List<ReleaseAsset> assets;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: UpdateStrings.dialogTitle,
      child: UpdateConfirmContent(
        owner: owner,
        repo: repo,
        currentTag: currentTag,
        latest: latest,
        assets: assets,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text(UpdateStrings.cancelButton),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text(UpdateStrings.confirmButton),
        ),
      ],
    );
  }
}
