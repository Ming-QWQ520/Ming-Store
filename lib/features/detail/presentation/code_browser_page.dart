import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import 'package:ming_store/app/router/route_paths.dart';
import 'package:ming_store/app/theme/app_glyphs.dart';
import 'package:ming_store/shared/widgets/app_state_views.dart';
import 'package:ming_store/features/detail/data/repo_list_providers.dart';
import 'package:ming_store/features/detail/l10n/detail_strings.dart';
import 'package:ming_store/features/detail/presentation/tabs/code_tab.dart';
import 'package:ming_store/features/detail/presentation/widgets/repo_scaffold.dart';

/// 目录浏览页：面包屑导航 + 当前分支的目录 / 文件列表。
/// `path` 与 `ref` 来自路由（path 为空表示根目录，ref 为空表示默认分支）。
class CodeBrowserPage extends ConsumerWidget {
  const CodeBrowserPage({
    super.key,
    required this.owner,
    required this.repo,
    this.path = '',
    this.ref,
  });

  final String owner;
  final String repo;
  final String path;
  final String? ref;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final branch = this.ref ?? '';
    final provider = contentsProvider(owner, repo, path, branch);
    final contents = ref.watch(provider);
    final sorted = sortContents(contents.value ?? const []);
    return RepoScaffold(
      title: _fileName(path).isEmpty ? '$owner/$repo' : _fileName(path),
      body: CustomScrollView(
        slivers: [
          const SliverToBoxAdapter(child: PageTopInset()),
          SliverToBoxAdapter(child: _Breadcrumb(owner: owner, repo: repo, path: path, branch: branch)),
          ...switch (contents) {
            AsyncError(:final error) => [
              SliverFillRemaining(
                hasScrollBody: false,
                child: ErrorView(
                  error: error,
                  onRetry: () => ref.invalidate(provider),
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
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
                sliver: SliverList.builder(
                  itemCount: sorted.length,
                  itemBuilder: (context, index) => Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Card(
                      key: ValueKey<String>('code-${sorted[index].path}'),
                      onPressed: () => openContent(context, owner, repo, sorted[index], branch),
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                      child: FileRow(content: sorted[index]),
                    ),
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
      ),
    );
  }
}

String _fileName(String path) => path.split('/').where((segment) => segment.isNotEmpty).lastOrNull ?? '';

/// 面包屑：根（owner/repo）→ 各级目录，点击跳到对应目录。
class _Breadcrumb extends StatelessWidget {
  const _Breadcrumb({
    required this.owner,
    required this.repo,
    required this.path,
    required this.branch,
  });

  final String owner;
  final String repo;
  final String path;
  final String branch;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final segments = path.split('/').where((segment) => segment.isNotEmpty).toList();
    final crumbs = <Widget>[
      TextButton(
        key: const ValueKey<String>('breadcrumb-root'),
        onPressed: () => context.push(RoutePaths.tree(owner, repo, ref: branch)),
        child: Text('$owner/$repo'),
      ),
    ];
    var current = '';
    for (final segment in segments) {
      current = current.isEmpty ? segment : '$current/$segment';
      crumbs.add(GlyphIcon(AppGlyphs.chevronForward, size: 14, color: colorScheme.onSurfaceVariant));
      crumbs.add(
        TextButton(
          key: ValueKey<String>('breadcrumb-$current'),
          onPressed: () => context.push(RoutePaths.tree(owner, repo, path: current, ref: branch)),
          child: Text(segment),
        ),
      );
    }
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(children: crumbs),
    );
  }
}
