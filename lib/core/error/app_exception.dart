/// 应用统一异常模型。
///
/// 网络异常、超时、服务端业务错误、解析错误分别映射到不同子类，
/// UI 层通过 [AppException.userMessage] 展示友好文案，技术细节只进日志。
class AppException implements Exception {
  const AppException(this.userMessage, {this.cause, this.stackTrace});

  /// 可直接展示给用户的中文文案。
  final String userMessage;

  /// 原始异常（用于日志）。
  final Object? cause;

  final StackTrace? stackTrace;

  @override
  String toString() => '$runtimeType: $userMessage';
}

/// 网络不可用 / 连接失败。
class NetworkException extends AppException {
  const NetworkException({
    String userMessage = '网络连接失败，请检查网络后重试',
    super.cause,
    super.stackTrace,
  }) : super(userMessage);
}

/// 请求超时（命名避免与 dart:async 的 TimeoutException 冲突）。
class RequestTimeoutException extends AppException {
  const RequestTimeoutException({
    String userMessage = '请求超时，请稍后重试',
    super.cause,
    super.stackTrace,
  }) : super(userMessage);
}

/// GitHub 或第三方服务端返回的错误（含 HTTP 状态码）。
class ServerException extends AppException {
  const ServerException({
    required this.statusCode,
    String userMessage = '服务暂时不可用，请稍后重试',
    this.serverMessage,
    super.cause,
    super.stackTrace,
  }) : super(userMessage);

  final int statusCode;

  /// 服务端返回的原始错误信息（仅记录日志，不直接展示）。
  final String? serverMessage;
}

/// GitHub API 速率限制（403 / 429）。
class RateLimitException extends ServerException {
  const RateLimitException({
    required this.resetAt,
    int statusCode = 429,
    String userMessage = '请求过于频繁，已触发 GitHub API 速率限制',
    String? serverMessage,
    super.cause,
    super.stackTrace,
  }) : super(
         statusCode: statusCode,
         userMessage: userMessage,
         serverMessage: serverMessage,
       );

  /// 配额重置时间（本地时间）。
  final DateTime resetAt;

  /// 剩余秒数（不足 1 秒按 1 秒计）。
  int get secondsUntilReset {
    final diff = resetAt.difference(DateTime.now()).inSeconds;
    return diff < 1 ? 1 : diff;
  }
}

/// 仓库私有或无权限访问（401 / 404 时的常见情况）。
class AuthenticationException extends ServerException {
  const AuthenticationException({
    int statusCode = 401,
    String userMessage = '该仓库为私有或无权访问，当前不支持私有仓库浏览',
    String? serverMessage,
    super.cause,
    super.stackTrace,
  }) : super(
         statusCode: statusCode,
         userMessage: userMessage,
         serverMessage: serverMessage,
       );
}

/// 响应解析失败。
class ParseException extends AppException {
  const ParseException({
    String userMessage = '数据解析失败',
    this.field,
    super.cause,
    super.stackTrace,
  }) : super(userMessage);

  final String? field;
}

/// 本地存储读写失败。
class StorageException extends AppException {
  const StorageException({
    String userMessage = '本地存储读写失败',
    super.cause,
    super.stackTrace,
  }) : super(userMessage);
}

/// 文件哈希校验失败。
class HashMismatchException extends AppException {
  const HashMismatchException({
    required this.expected,
    required this.actual,
    super.cause,
  }) : super('文件校验失败，已下载文件与发布方提供的 SHA-256 不一致');

  final String expected;
  final String actual;
}

/// LLM 翻译服务错误。
class TranslationException extends AppException {
  const TranslationException({
    String userMessage = '翻译失败，请检查翻译供应商配置',
    this.providerId,
    super.cause,
    super.stackTrace,
  }) : super(userMessage);

  final String? providerId;
}

/// 把任意异常转换为 [AppException]；未知异常包装为 [AppException]。
AppException toAppException(Object error) {
  if (error is AppException) return error;
  return AppException('发生未知错误，请稍后重试', cause: error);
}
