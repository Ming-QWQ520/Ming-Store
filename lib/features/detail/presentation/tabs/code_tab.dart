import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import 'package:ming_store/app/router/route_paths.dart';
import 'package:ming_store/app/theme/app_glyphs.dart';
import 'package:ming_store/core/network/github_models.dart';
import 'package:ming_store/shared/utils/format_utils.dart';
import 'package:ming_store/shared/widgets/app_state_views.dart';
import 'package:ming_store/shared/widgets/external_link.dart';
import 'package:ming_store/features/detail/data/repo_list_providers.dart';
import 'package:ming_store/features/detail/l10n/detail_strings.dart';

/// 代码 Tab：当前分支根目录文件树（目录优先），点击进入目录浏览或文件查看。
class CodeTab extends ConsumerWidget {
  const CodeTab({
    super.key,
    required this.owner,
    required this.repo,
    required this.branch,
  });

  final String owner;
  final String repo;
  final String branch;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final contents = ref.watch(contentsProvider(owner, repo, '', branch));
    final sorted = sortContents(contents.value ?? const <RepoContent>[]);
    return CustomScrollView(
      controller: PrimaryScrollController.maybeOf(context),
      slivers: [
        ...switch (contents) {
          AsyncError(:final error) => [
            SliverFillRemaining(
              hasScrollBody: false,
              child: ErrorView(
                error: error,
                onRetry: () => ref.invalidate(contentsProvider(owner, repo, '', branch)),
              ),
            ),
          ],
          AsyncData(:final value) when value.isEmpty && !contents.isLoading => [
            SliverFillRemaining(
              hasScrollBody: false,
              child: const EmptyView(message: DetailStrings.noFiles),
            ),
          ],
          AsyncData() => [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              sliver: SliverList.builder(
                itemCount: sorted.length,
                itemBuilder: (context, index) => FileRow(
                  key: ValueKey<String>('code-${sorted[index].path}'),
                  content: sorted[index],
                  onTap: () => openContent(context, owner, repo, sorted[index], branch),
                ),
              ),
            ),
          ],
          _ => [
            SliverFillRemaining(hasScrollBody: false, child: const LoadingView()),
          ],
        },
        SliverToBoxAdapter(child: SizedBox(height: context.bottomInset)),
      ],
    );
  }
}

/// 目录优先，其次按名称排序。
List<RepoContent> sortContents(List<RepoContent> items) {
  final sorted = List<RepoContent>.of(items);
  sorted.sort((a, b) {
    if (a.isDir != b.isDir) {
      return a.isDir ? -1 : 1;
    }
    return a.name.toLowerCase().compareTo(b.name.toLowerCase());
  });
  return sorted;
}

/// 点击目录 / 文件后的跳转。
void openContent(
  BuildContext context,
  String owner,
  String repo,
  RepoContent content,
  String branch,
) {
  if (content.isDir) {
    context.push(
      RoutePaths.tree(owner, repo, path: content.path, ref: branch),
    );
  } else if (content.isFile) {
    context.push(
      RoutePaths.blob(owner, repo, path: content.path, ref: branch),
    );
  } else {
    openExternalLink(context, content.htmlUrl);
  }
}

/// 文件 / 目录行：类型标记（扩展名或「目录」）、名称、大小。
class FileRow extends StatelessWidget {
  const FileRow({super.key, required this.content, this.onTap});

  final RepoContent content;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final caption = AppTextStyle.caption1.of(context).copyWith(
      color: colorScheme.onSurfaceVariant,
    );
    final typeLabel = content.isDir
        ? DetailStrings.folder
        : content.extension.isNotEmpty
        ? content.extension.toUpperCase()
        : DetailStrings.file;
    return PressRegion(
      onTap: onTap,
      shape: AppShape.sm,
      child: ListRow(
        leading: TonalChip(
          label: typeLabel,
          color: content.isDir
              ? colorScheme.primaryContainer
              : colorScheme.surfaceContainerHighest,
          foregroundColor: content.isDir
              ? colorScheme.onPrimaryContainer
              : colorScheme.onSurfaceVariant,
        ),
        title: Text(
          content.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyle.subheadline.of(context).copyWith(
            fontWeight: content.isDir ? FontWeight.w600 : null,
          ),
        ),
        trailing: content.isFile
            ? Text(formatBytes(content.size), style: caption)
            : const GlyphIcon(AppGlyphs.chevronForward),
      ),
    );
  }
}
