import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

import 'package:ming_store/features/detail/l10n/detail_strings.dart';

/// 一行 diff。
class DiffLine {
  const DiffLine({
    required this.kind,
    required this.text,
    this.oldLine,
    this.newLine,
  });

  final DiffLineKind kind;
  final String text;
  final int? oldLine;
  final int? newLine;
}

enum DiffLineKind { header, context, addition, deletion, note }

final RegExp _hunkHeader = RegExp(r'^@@ -(\d+)(?:,\d+)? \+(\d+)(?:,\d+)? @@');

/// 解析统一 diff（GitHub 的 `patch` 字段），同时推算新旧行号。
List<DiffLine> parsePatch(String patch) {
  final lines = <DiffLine>[];
  int? oldLine;
  int? newLine;
  final rawLines = patch.split('\n');
  // 末尾换行会产生一个空元素，不属于内容。
  final end = rawLines.isNotEmpty && rawLines.last.isEmpty
      ? rawLines.length - 1
      : rawLines.length;
  for (var index = 0; index < end; index++) {
    final raw = rawLines[index];
    if (raw.startsWith('@@')) {
      final match = _hunkHeader.firstMatch(raw);
      oldLine = match == null ? null : int.parse(match.group(1)!);
      newLine = match == null ? null : int.parse(match.group(2)!);
      lines.add(DiffLine(kind: DiffLineKind.header, text: raw));
      continue;
    }
    if (raw.startsWith('diff ') ||
        raw.startsWith('index ') ||
        raw.startsWith('--- ') ||
        raw.startsWith('+++ ')) {
      continue;
    }
    if (raw.startsWith(r'\')) {
      lines.add(DiffLine(kind: DiffLineKind.note, text: raw));
      continue;
    }
    if (raw.startsWith('+')) {
      lines.add(
        DiffLine(
          kind: DiffLineKind.addition,
          text: raw.substring(1),
          newLine: newLine,
        ),
      );
      if (newLine != null) {
        newLine++;
      }
      continue;
    }
    if (raw.startsWith('-')) {
      lines.add(
        DiffLine(
          kind: DiffLineKind.deletion,
          text: raw.substring(1),
          oldLine: oldLine,
        ),
      );
      if (oldLine != null) {
        oldLine++;
      }
      continue;
    }
    final text = raw.startsWith(' ') ? raw.substring(1) : raw;
    lines.add(
      DiffLine(
        kind: DiffLineKind.context,
        text: text,
        oldLine: oldLine,
        newLine: newLine,
      ),
    );
    if (oldLine != null) {
      oldLine++;
    }
    if (newLine != null) {
      newLine++;
    }
  }
  return lines;
}

/// 统一 diff 渲染：旧 / 新行号 + 增删标记 + 内容；新增 / 删除行按主题色着色，等宽字体。
class DiffView extends StatelessWidget {
  const DiffView({super.key, required this.lines});

  final List<DiffLine> lines;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [for (final line in lines) DiffLineView(line: line)],
    );
  }
}

/// 单行 diff。
class DiffLineView extends StatelessWidget {
  const DiffLineView({super.key, required this.line});

  final DiffLine line;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final style = AppTextStyle.caption1.of(context).copyWith(
      fontFamily: 'monospace',
      color: colorScheme.onSurface,
      height: 1.5,
    );
    final numberStyle = style.copyWith(
      color: colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
    );
    final Color? background;
    final Color foreground;
    final String marker;
    switch (line.kind) {
      case DiffLineKind.addition:
        background = colorScheme.primaryContainer.withValues(alpha: 0.45);
        foreground = colorScheme.onPrimaryContainer;
        marker = '+';
      case DiffLineKind.deletion:
        background = colorScheme.errorContainer.withValues(alpha: 0.45);
        foreground = colorScheme.onErrorContainer;
        marker = '-';
      case DiffLineKind.header:
        background = colorScheme.surfaceContainerHighest;
        foreground = colorScheme.onSurfaceVariant;
        marker = '@';
      case DiffLineKind.note:
        background = null;
        foreground = colorScheme.onSurfaceVariant;
        marker = r'\';
      case DiffLineKind.context:
        background = null;
        foreground = colorScheme.onSurface;
        marker = ' ';
    }
    return DecoratedBox(
      decoration: BoxDecoration(color: background),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
        child: Row(
          children: [
            SizedBox(
              width: 40,
              child: Text(
                line.oldLine?.toString() ?? '',
                style: numberStyle,
                textAlign: TextAlign.right,
              ),
            ),
            const SizedBox(width: 12),
            SizedBox(
              width: 40,
              child: Text(
                line.newLine?.toString() ?? '',
                style: numberStyle,
                textAlign: TextAlign.right,
              ),
            ),
            const SizedBox(width: 8),
            Text(marker, style: style.copyWith(color: foreground)),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                line.text,
                style: style.copyWith(color: foreground),
                softWrap: true,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 文件变更状态（GitHub `status` 字段）的中文文案；未知状态原样显示。
String changeStatusLabel(String status) => switch (status) {
  'added' => DetailStrings.changeAdded,
  'modified' => DetailStrings.changeModified,
  'removed' => DetailStrings.changeRemoved,
  'renamed' => DetailStrings.changeRenamed,
  'copied' => DetailStrings.changeCopied,
  'changed' => DetailStrings.changeChanged,
  _ => status,
};

/// 文件变更摘要：文件名、状态、+/- 行数；`patch` 为空（二进制 / 过大）时给出提示。
class CommitFileHeader extends StatelessWidget {
  const CommitFileHeader({
    super.key,
    required this.filename,
    required this.status,
    required this.additions,
    required this.deletions,
    required this.hasPatch,
  });

  final String filename;
  final String status;
  final int additions;
  final int deletions;
  final bool hasPatch;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final caption = AppTextStyle.caption1.of(context);
    return Row(
      children: [
        Expanded(
          child: Text(
            filename,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyle.subheadline.of(context, emphasized: true),
          ),
        ),
        const SizedBox(width: 8),
        if (status.isNotEmpty) ...[
          Text(changeStatusLabel(status), style: caption.copyWith(color: colorScheme.onSurfaceVariant)),
          const SizedBox(width: 8),
        ],
        Text(
          '+$additions',
          key: ValueKey<String>('diff-additions-$filename'),
          style: caption.copyWith(color: colorScheme.primary),
        ),
        const SizedBox(width: 4),
        Text(
          '-$deletions',
          key: ValueKey<String>('diff-deletions-$filename'),
          style: caption.copyWith(color: colorScheme.error),
        ),
        if (!hasPatch) ...[
          const SizedBox(width: 8),
          Text(
            additions == 0 && deletions == 0
                ? DetailStrings.binaryFileHint
                : DetailStrings.patchTooLargeHint,
            style: caption.copyWith(color: colorScheme.onSurfaceVariant),
          ),
        ],
      ],
    );
  }
}
