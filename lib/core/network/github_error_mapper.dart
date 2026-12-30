import 'package:dio/dio.dart';

import 'package:ming_store/core/error/app_exception.dart';
import 'package:ming_store/core/network/dio_error_mapper.dart';

/// GitHub REST API 的错误映射。
///
/// GitHub 用 403 同时表达「速率限制」和「无权限」，只能借助响应头区分；
/// 私有仓库统一返回 404 以避免泄露其存在，因此 404 的文案同时覆盖两种情况。
AppException mapGitHubError(DioException error) {
  final transport = mapDioTransportError(error);
  if (transport != null) return transport;

  final response = error.response;
  // 走到这里一定是 badResponse，状态码必然存在；兜底为 0 只为类型安全。
  final status = response?.statusCode ?? 0;
  final headers = response?.headers;
  final serverMessage = _serverMessage(response?.data);

  // 二级速率限制可能返回 403 且不带 x-ratelimit-remaining: 0，只带 retry-after。
  if (status == 403 || status == 429) {
    final remaining = _header(headers, 'x-ratelimit-remaining');
    final retryAfter = _header(headers, 'retry-after');
    if (status == 429 || remaining == '0' || retryAfter != null) {
      return RateLimitException(
        resetAt: _resetTime(headers),
        statusCode: status,
        serverMessage: serverMessage,
        cause: error,
        stackTrace: error.stackTrace,
      );
    }
  }
  if (status == 401) {
    return AuthenticationException(
      statusCode: status,
      serverMessage: serverMessage,
      cause: error,
      stackTrace: error.stackTrace,
    );
  }
  if (status == 404) {
    return ServerException(
      statusCode: status,
      userMessage: '仓库不存在或为私有仓库',
      serverMessage: serverMessage,
      cause: error,
      stackTrace: error.stackTrace,
    );
  }
  return ServerException(
    statusCode: status,
    serverMessage: serverMessage,
    cause: error,
    stackTrace: error.stackTrace,
  );
}

String? _header(Headers? headers, String name) {
  final values = headers?[name];
  if (values == null || values.isEmpty) return null;
  return values.first;
}

/// 响应体中的 `message` 字段，仅用于日志排查。
String? _serverMessage(Object? data) {
  if (data is! Map) return null;
  final message = data['message'];
  return message == null ? null : message.toString();
}

/// 配额重置时间：优先 `x-ratelimit-reset`（epoch 秒），其次 `retry-after`（秒），
/// 都缺失时按 1 分钟后估算，避免显示负数倒计时。
DateTime _resetTime(Headers? headers) {
  final resetEpoch = int.tryParse(_header(headers, 'x-ratelimit-reset') ?? '');
  if (resetEpoch != null && resetEpoch > 0) {
    return DateTime.fromMillisecondsSinceEpoch(resetEpoch * 1000);
  }
  final retryAfter = int.tryParse(_header(headers, 'retry-after') ?? '');
  if (retryAfter != null && retryAfter > 0) {
    return DateTime.now().add(Duration(seconds: retryAfter));
  }
  return DateTime.now().add(const Duration(minutes: 1));
}
