import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart';

import 'package:ming_store/core/download/download_manager.dart';
import 'package:ming_store/shared/widgets/app_state_views.dart';
import 'package:ming_store/features/detail/data/repo_detail_providers.dart';
import 'package:ming_store/features/detail/data/repo_item_providers.dart';
import 'package:ming_store/features/detail/l10n/detail_strings.dart';
import 'package:ming_store/features/detail/presentation/widgets/code_view.dart';
import 'package:ming_store/features/detail/presentation/widgets/repo_scaffold.dart';

/// 预览文本的字符数上限：超过则提示文件过大。
const int filePreviewLimit = 512 * 1024;

/// 常见二进制文件扩展名。
const Set<String> _binaryExtensions = <String>{
  'png', 'jpg', 'jpeg', 'gif', 'webp', 'bmp', 'ico', 'psd', 'tif', 'tiff',
  'pdf', 'zip', 'gz', 'tgz', 'bz2', 'xz', '7z', 'rar', 'jar', 'war', 'apk',
  'exe', 'dll', 'so', 'dylib', 'bin', 'class', 'pyd', 'o', 'a', 'lib',
  'woff', 'woff2', 'ttf', 'otf', 'eot', 'mp3', 'mp4', 'mov', 'avi', 'mkv',
  'ogg', 'wav', 'flac', 'webm', 'wasm', 'iso', 'img', 'db', 'sqlite',
};

/// 根据文件名判断是否为二进制文件。
bool isBinaryFile(String fileName) {
  final dot = fileName.lastIndexOf('.');
  if (dot < 0 || dot == fileName.length - 1) {
    return false;
  }
  return _binaryExtensions.contains(fileName.substring(dot + 1).toLowerCase());
}

/// 文件查看页：文本按扩展名语法高亮；二进制 / 超大文件提示不可预览并提供下载。
class FileViewerPage extends ConsumerWidget {
  const FileViewerPage({
    super.key,
    required this.owner,
    required this.repo,
    required this.path,
    this.ref,
  });

  final String owner;
  final String repo;
  final String path;
  final String? ref;

  String get _fileName => path.split('/').last;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = _fileName;
    final gitRef = this.ref ?? '';
    final binary = isBinaryFile(name);
    final provider = fileTextProvider(owner, repo, path, gitRef);
    // 二进制文件不请求文本内容，直接提示下载。
    final text = binary ? null : ref.watch(provider);
    return RepoScaffold(
      title: name,
      actions: [
        TextButton(
          key: const ValueKey<String>('file-download'),
          onPressed: () => _download(context, ref, gitRef: gitRef),
          child: Text(DetailStrings.downloadFile),
        ),
      ],
      body: CustomScrollView(
        slivers: [
          const SliverToBoxAdapter(child: PageTopInset()),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Text(
                path,
                style: AppTextStyle.footnote.of(context).copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
          if (binary)
            SliverFillRemaining(
              hasScrollBody: false,
              child: EmptyView(
                message: DetailStrings.binaryFile,
                action: FilledButton(
                  onPressed: () => _download(context, ref, gitRef: gitRef),
                  child: Text(DetailStrings.downloadFile),
                ),
              ),
            )
          else ...switch (text!) {
            AsyncError(:final error) => [
              SliverFillRemaining(
                hasScrollBody: false,
                child: ErrorView(
                  error: error,
                  onRetry: () => ref.invalidate(provider),
                ),
              ),
            ],
            AsyncData(:final value) when value.length > filePreviewLimit => [
              SliverFillRemaining(
                hasScrollBody: false,
                child: EmptyView(
                  message: DetailStrings.fileTooLarge,
                  action: FilledButton(
                    onPressed: () => _download(context, ref, gitRef: gitRef),
                    child: Text(DetailStrings.downloadFile),
                  ),
                ),
              ),
            ],
            AsyncData(:final value) => [
              SliverToBoxAdapter(
                key: const ValueKey<String>('file-code'),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: SelectionArea(
                    child: CodeView(
                      code: value,
                      language: highlightLanguageFor(name),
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

  /// 通过 gh-proxy 走下载管理器保存原始文件。
  Future<void> _download(BuildContext context, WidgetRef ref, {required String gitRef}) async {
    final defaultBranch = ref.read(repoDetailProvider(owner, repo)).value?.defaultBranch ?? 'main';
    final branch = gitRef.isEmpty ? defaultBranch : gitRef;
    // 路径中的空格、括号等字符必须转义，否则拼出的地址无法访问。
    final encodedPath = path.split('/').map(Uri.encodeComponent).join('/');
    final url = 'https://raw.githubusercontent.com/$owner/$repo/$branch/$encodedPath';
    await ref.read(downloadManagerProvider.notifier).enqueue(
      owner: owner,
      repo: repo,
      url: url,
      fileName: _fileName,
      releaseTag: '',
      isApk: false,
    );
    if (context.mounted) {
      BannerHost.maybeOf(context)?.show(
        DetailStrings.downloadQueued,
        level: BannerLevel.success,
      );
    }
  }
}
