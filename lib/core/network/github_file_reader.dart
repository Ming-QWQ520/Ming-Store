import 'package:dio/dio.dart';
import 'package:ming_store/core/error/app_exception.dart';
import 'package:ming_store/core/network/gh_proxy.dart';
import 'package:ming_store/core/network/github_content_decoder.dart';
import 'package:ming_store/core/network/github_error_mapper.dart';
import 'package:ming_store/core/network/github_models.dart';
import 'package:ming_store/core/network/github_requester.dart';

/// 仓库文件内容读取：优先 contents API 的 base64 内容，否则回退到 `download_url`。
class GitHubFileReader {
  GitHubFileReader({required GitHubRequester requester, required Dio dio, required this.useGhProxy})
    : _requester = requester,
      _dio = dio;

  final GitHubRequester _requester;
  final Dio _dio;
  final bool useGhProxy;

  /// contents API 的文件元信息（文件 ≤1MB 时自带 base64 内容）。
  Future<RepoContent> fileInfo(String owner, String repo, String path, String? ref) async =>
      RepoContent.fromJson(
        GitHubRequester.asMap(
          await _requester.get(
            '/repos/$owner/$repo/contents${GitHubRequester.encodedPath(path)}',
            query: GitHubRequester.refQuery(ref),
          ),
          'contents',
        ),
      );

  /// README 原文；不存在时抛出带「该仓库没有 README」文案的 [ServerException]。
  Future<String> readmeText(String owner, String repo, String? ref) async {
    try {
      final readme = RepoContent.fromJson(
        GitHubRequester.asMap(
          await _requester.get('/repos/$owner/$repo/readme', query: GitHubRequester.refQuery(ref)),
          'readme',
        ),
      );
      // 超过 1 MB 的 README 不带 base64 内容（encoding 为 none），需要回退到 download_url。
      if (readme.content.isEmpty && readme.downloadUrl.isNotEmpty) {
        return await _downloadText(readme.downloadUrl);
      }
      return GitHubContentDecoder.decodeBase64Text(readme.content, field: 'readme.content');
    } on ServerException catch (e) {
      if (e.statusCode != 404) rethrow;
      throw ServerException(
        statusCode: 404,
        userMessage: '该仓库没有 README',
        serverMessage: e.serverMessage,
        cause: e,
        stackTrace: e.stackTrace,
      );
    }
  }

  /// 文本文件内容；二进制文件抛出 [AppException]。
  Future<String> fileText(String owner, String repo, String path, String? ref) async {
    final file = await fileInfo(owner, repo, path, ref);
    if (file.content.isNotEmpty) {
      return GitHubContentDecoder.decodeBase64Text(file.content);
    }
    if (file.downloadUrl.isNotEmpty) return _downloadText(file.downloadUrl);
    // 超过 100 MB 的文件 GitHub 不提供内容，子模块也没有可下载地址。
    throw const AppException('该文件过大或类型不支持在线预览，请下载后查看');
  }

  /// 经 gh-proxy（开关开启时）拉取原始文件；绝不携带令牌，避免泄露给第三方代理。
  Future<String> _downloadText(String downloadUrl) async {
    var text = '';
    String? contentType;
    try {
      final response = await _dio.get<String>(
        GhProxy.wrap(downloadUrl, enabled: useGhProxy),
        options: Options(
          responseType: ResponseType.plain,
          headers: const <String, Object>{'Accept': '*/*'},
        ),
      );
      text = response.data ?? '';
      final types = response.headers['content-type'];
      contentType = types == null || types.isEmpty ? null : types.first;
    } on DioException catch (e) {
      throw mapGitHubError(e);
    }
    GitHubContentDecoder.ensureText(text, contentType: contentType);
    return text;
  }
}
