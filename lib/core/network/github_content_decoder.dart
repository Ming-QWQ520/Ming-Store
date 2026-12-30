import 'dart:convert';
import 'dart:typed_data';

import 'package:ming_store/core/error/app_exception.dart';

/// contents / readme 接口返回内容的解码与二进制识别。
abstract final class GitHubContentDecoder {
  static const String binaryMessage = '该文件为二进制文件，无法预览';

  /// 已知按文本处理的 `application/*` 类型；其余 `application/*`（octet-stream、zip、apk 等）视为二进制。
  static const Set<String> _textApplicationTypes = <String>{
    'application/ecmascript',
    'application/geo+json',
    'application/graphql',
    'application/javascript',
    'application/json',
    'application/ld+json',
    'application/manifest+json',
    'application/sql',
    'application/toml',
    'application/x-httpd-php',
    'application/x-javascript',
    'application/x-ndjson',
    'application/x-python',
    'application/x-sh',
    'application/x-yaml',
    'application/xhtml+xml',
    'application/xml',
    'application/yaml',
  };

  /// 解码 contents API 的 `content` 字段（base64，每 60 字符带一个换行）。
  static String decodeBase64Text(String content, {String field = 'content'}) {
    final compact = content.replaceAll(RegExp(r'\s+'), '');
    if (compact.isEmpty) return '';
    final Uint8List bytes;
    try {
      bytes = base64Decode(compact);
    } on FormatException catch (e, s) {
      throw ParseException(field: field, cause: e, stackTrace: s);
    }
    return decodeText(bytes);
  }

  /// 字节 → UTF-8 文本；非法 UTF-8 序列或 NUL 字节都说明这是二进制文件。
  static String decodeText(Uint8List bytes) {
    final String text;
    try {
      text = utf8.decode(bytes);
    } on FormatException catch (e, s) {
      throw AppException(binaryMessage, cause: e, stackTrace: s);
    }
    // 部分 README 带 UTF-8 BOM；不剥离的话首个标题前会多出一个不可见字符。
    final body = text.startsWith('\uFEFF') ? text.substring(1) : text;
    ensureText(body);
    return body;
  }

  /// 校验已解码文本可预览：含 NUL 或响应头声明为非文本类型即视为二进制。
  static void ensureText(String text, {String? contentType}) {
    if (text.contains('\u0000')) {
      throw const AppException(binaryMessage);
    }
    if (contentType != null && !isTextContentType(contentType)) {
      throw const AppException(binaryMessage);
    }
  }

  static bool isTextContentType(String contentType) {
    final type = contentType.split(';').first.trim().toLowerCase();
    if (type.isEmpty) return true;
    if (type.startsWith('text/')) return true;
    if (type == 'application/json' || type.endsWith('+json')) return true;
    if (type.endsWith('+xml')) return true;
    return _textApplicationTypes.contains(type);
  }
}
