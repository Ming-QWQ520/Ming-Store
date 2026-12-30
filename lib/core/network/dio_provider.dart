import 'package:dio/dio.dart';
import 'package:ming_store/core/network/github_api_impl.dart';
import 'package:ming_store/core/network/logging_interceptor.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'dio_provider.g.dart';

/// GitHub API 使用的全局 Dio 实例（保活，避免每次请求重建连接池）。
///
/// 翻译供应商的请求不共用此实例：它的默认请求头是 GitHub 专用的，
/// 发给第三方 LLM 接口既多余又可能被严格的服务端拒绝。
@Riverpod(keepAlive: true)
Dio dio(Ref ref) {
  final client = Dio(GitHubApiImpl.baseOptions());
  client.interceptors.add(LoggingInterceptor());
  ref.onDispose(client.close);
  return client;
}
