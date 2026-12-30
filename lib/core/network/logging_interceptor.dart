import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

/// 网络请求日志拦截器：只输出方法、地址、状态码与脱敏后的请求头。
///
/// 鉴权头（GitHub 令牌、翻译 API Key）一旦进入日志就可能随日志泄露，
/// 因此这些头只记录 `***` 占位；请求体可能包含完整 README，也不记录。
class LoggingInterceptor extends Interceptor {
  LoggingInterceptor({
    bool enabled = kDebugMode,
    void Function(String line)? log,
  }) : _enabled = enabled,
       _log = log ?? _defaultLog;

  // debugPrint 带可选的 wrapWidth 参数，直接用 `??` 合并两种函数类型会丢失类型信息。
  static void _defaultLog(String line) => debugPrint(line);

  /// 需要脱敏的请求头（小写比较）。
  static const Set<String> sensitiveHeaders = <String>{
    'api-key',
    'authorization',
    'cookie',
    'proxy-authorization',
    'set-cookie',
    'x-api-key',
  };

  final bool _enabled;
  final void Function(String line) _log;

  /// 返回脱敏后的请求头描述，便于在不泄露密钥的前提下排查请求问题。
  static String describeHeaders(Map<String, dynamic> headers) {
    final entries = <String>[];
    for (final entry in headers.entries) {
      final name = entry.key.toLowerCase();
      final value = sensitiveHeaders.contains(name)
          ? '***'
          : entry.value.toString();
      entries.add('$name: $value');
    }
    entries.sort();
    return '{${entries.join(', ')}}';
  }

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (_enabled) {
      _log('--> ${options.method} ${options.uri}');
      _log('    headers: ${describeHeaders(options.headers)}');
    }
    handler.next(options);
  }

  @override
  void onResponse(Response<dynamic> response, ResponseInterceptorHandler handler) {
    if (_enabled) {
      _log(
        '<-- ${response.statusCode} ${response.requestOptions.method} '
        '${response.requestOptions.uri}',
      );
    }
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    if (_enabled) {
      final status = err.response?.statusCode;
      _log(
        '<-- ERROR ${status ?? err.type.name} ${err.requestOptions.method} '
        '${err.requestOptions.uri}',
      );
    }
    handler.next(err);
  }
}
