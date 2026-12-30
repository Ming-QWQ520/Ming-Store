import 'package:dio/dio.dart';
import 'package:ming_store/core/error/app_exception.dart';
import 'package:ming_store/core/network/github_error_mapper.dart';

/// GitHub API 的底层请求与解析辅助，供 [GitHubApiImpl] 的各个接口方法复用。
class GitHubRequester {
  GitHubRequester({required Dio dio, this.token = ''}) : _dio = dio;

  /// GitHub 单页上限。
  static const int maxPerPage = 100;

  final Dio _dio;
  final String token;

  /// 发送 GET 请求并返回解码后的响应体；所有错误映射为 [AppException]。
  ///
  /// [authenticated] 为 false 时不携带令牌（用于非 GitHub 域名的请求）。
  Future<Object?> get(
    String path, {
    Map<String, Object?> query = const <String, Object?>{},
  }) async {
    try {
      final response = await _dio.get<Object?>(
        path,
        queryParameters: query,
        options: Options(headers: _headers()),
      );
      return response.data;
    } on DioException catch (e) {
      throw mapGitHubError(e);
    } on AppException {
      rethrow;
    } on Object catch (e, s) {
      throw AppException('请求失败，请稍后重试', cause: e, stackTrace: s);
    }
  }

  Future<List<Map<String, Object?>>> list(
    String path,
    Map<String, Object?> query,
    String field,
  ) async => asList(await get(path, query: query), field);

  Map<String, Object> _headers() => <String, Object>{
    if (token.isNotEmpty) 'Authorization': 'Bearer $token',
  };

  /// 响应体 → 对象；类型不符视为解析失败。
  static Map<String, Object?> asMap(Object? data, String field) {
    if (data is Map<String, Object?>) return data;
    try {
      if (data is Map) return Map<String, Object?>.from(data);
    } on TypeError catch (e, s) {
      throw ParseException(field: field, cause: e, stackTrace: s);
    }
    throw ParseException(field: field);
  }

  /// 响应体 → 对象数组；204 / 空正文（如空仓库的贡献者列表）视为空数组。
  static List<Map<String, Object?>> asList(Object? data, String field) {
    if (data == null || data == '') return const <Map<String, Object?>>[];
    if (data is! List) throw ParseException(field: field);
    return data.map((item) => asMap(item, field)).toList(growable: false);
  }

  /// 页码最小为 1，每页条数限制在 1..100。
  static Map<String, Object?> paging(int page, int perPage) => <String, Object?>{
    'page': page < 1 ? 1 : page,
    'per_page': perPage < 1
        ? 1
        : (perPage > maxPerPage ? maxPerPage : perPage),
  };

  static int pageSize(int perPage) =>
      perPage < 1 ? 1 : (perPage > maxPerPage ? maxPerPage : perPage);

  static int pageNumber(int page) => page < 1 ? 1 : page;

  /// `ref` 为空表示默认分支，此时不传该参数。
  static Map<String, Object?> refQuery(String? ref) {
    if (ref == null || ref.isEmpty) return const <String, Object?>{};
    return <String, Object?>{'ref': ref};
  }

  /// 逐段编码路径，避免文件名中的 `/`、空格、`#` 等破坏 URL。
  static String encodedPath(String path) {
    final segments = path
        .split('/')
        .where((segment) => segment.isNotEmpty)
        .map(Uri.encodeComponent)
        .toList(growable: false);
    return segments.isEmpty ? '' : '/${segments.join('/')}';
  }
}
