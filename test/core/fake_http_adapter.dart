import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

/// 伪适配器的请求处理函数：返回响应体，或抛出异常模拟网络错误。
typedef FakeHandler =
    FutureOr<ResponseBody> Function(RequestOptions options, String? body);

/// 可复用的伪 HTTP 适配器：不发起任何真实网络请求。
///
/// 支持按顺序消费多个处理器（最后一个会一直重复使用），
/// 并记录每次请求的 [RequestOptions] 与发送的请求体，便于断言。
///
/// 适配器本身可被调用（见 [call]），因此 [FakeHttpAdapter.json] / [FakeHttpAdapter.text]
/// 返回的实例既能直接交给被测代码，也能作为处理器放进 [FakeHttpAdapter.sequence]。
class FakeHttpAdapter implements HttpClientAdapter {
  FakeHttpAdapter(FakeHandler handler) : _handlers = <FakeHandler>[handler];

  FakeHttpAdapter.sequence(List<FakeHandler> handlers)
    : _handlers = <FakeHandler>[...handlers];

  final List<FakeHandler> _handlers;
  final List<RequestOptions> requests = <RequestOptions>[];
  final List<String?> bodies = <String?>[];

  /// 本次请求使用的处理器：多个时按顺序消费，最后一个重复使用。
  FakeHandler _nextHandler() =>
      _handlers.length > 1 ? _handlers.removeAt(0) : _handlers.first;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final body = await _readBody(requestStream);
    bodies.add(body);
    return _nextHandler()(options, body);
  }

  /// 把适配器当作处理器调用；不记录请求，记录工作由外层适配器完成。
  FutureOr<ResponseBody> call(RequestOptions options, String? body) =>
      _nextHandler()(options, body);

  @override
  void close({bool force = false}) {}

  static Future<String?> _readBody(Stream<Uint8List>? stream) async {
    if (stream == null) return null;
    final bytes = await stream.expand<int>((chunk) => chunk).toList();
    return utf8.decode(bytes);
  }

  /// JSON 响应；必须带 `content-type: application/json`，dio 才会把正文解码为对象。
  static ResponseBody jsonResponse(
    Object? json, {
    int statusCode = 200,
    Map<String, List<String>> headers = const <String, List<String>>{},
  }) => ResponseBody.fromString(
    jsonEncode(json),
    statusCode,
    headers: <String, List<String>>{
      'content-type': <String>['application/json; charset=utf-8'],
      ...headers,
    },
  );

  /// 纯文本响应。
  static ResponseBody textResponse(
    String text, {
    int statusCode = 200,
    String contentType = 'text/plain; charset=utf-8',
    Map<String, List<String>> headers = const <String, List<String>>{},
  }) => ResponseBody.fromString(
    text,
    statusCode,
    headers: <String, List<String>>{
      'content-type': <String>[contentType],
      ...headers,
    },
  );

  /// 始终以 [data] 的 JSON 响应的适配器；需要自定义响应头时请用 [jsonResponse]。
  static FakeHttpAdapter json(Object? data, {int statusCode = 200}) =>
      FakeHttpAdapter((_, _) => jsonResponse(data, statusCode: statusCode));

  /// 始终以纯文本响应的适配器。
  static FakeHttpAdapter text(
    String text, {
    int statusCode = 200,
    String contentType = 'text/plain; charset=utf-8',
  }) => FakeHttpAdapter(
    (_, _) => textResponse(text, statusCode: statusCode, contentType: contentType),
  );

  /// 直接抛出 [error]（dio 会把非 DioException 包装为 unknown 类型）。
  static FakeHandler failure(Object error) => (_, _) => throw error;

  /// 模拟连接失败（与 IO 适配器一致抛出 connectionError 类型的 DioException）。
  static FakeHandler connectionError() =>
      (options, _) => throw DioException.connectionError(
        requestOptions: options,
        reason: 'fake connection error',
      );

  /// 模拟接收超时。
  static FakeHandler receiveTimeout() =>
      (options, _) => throw DioException.receiveTimeout(
        timeout: const Duration(seconds: 30),
        requestOptions: options,
      );
}
