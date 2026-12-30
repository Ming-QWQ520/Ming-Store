import 'dart:io';

import 'package:dio/dio.dart';

import 'package:ming_store/core/error/app_exception.dart';

/// dio 传输层异常（连接失败 / 超时 / 取消 / 未知）到 [AppException] 的通用映射。
///
/// HTTP 状态码错误（[DioExceptionType.badResponse]）与业务强相关，这里返回 `null`
/// 交给调用方按 GitHub / 翻译供应商各自的规则处理，避免把「404」误解成统一的含义。
AppException? mapDioTransportError(DioException error) {
  switch (error.type) {
    case DioExceptionType.badResponse:
      return null;
    case DioExceptionType.connectionTimeout:
    case DioExceptionType.sendTimeout:
    case DioExceptionType.receiveTimeout:
    case DioExceptionType.transformTimeout:
      return RequestTimeoutException(
        cause: error,
        stackTrace: error.stackTrace,
      );
    case DioExceptionType.connectionError:
    case DioExceptionType.badCertificate:
      return NetworkException(cause: error, stackTrace: error.stackTrace);
    case DioExceptionType.cancel:
      return AppException(
        '请求已取消',
        cause: error,
        stackTrace: error.stackTrace,
      );
    case DioExceptionType.unknown:
      return _fromUnknown(error);
  }
}

AppException _fromUnknown(DioException error) {
  final cause = error.error;
  if (cause is AppException) return cause;
  if (cause is SocketException ||
      cause is HttpException ||
      cause is HandshakeException) {
    return NetworkException(cause: error, stackTrace: error.stackTrace);
  }
  if (cause is FormatException) {
    return ParseException(
      cause: error,
      stackTrace: error.stackTrace,
    );
  }
  return AppException(
    '发生未知错误，请稍后重试',
    cause: error,
    stackTrace: error.stackTrace,
  );
}
