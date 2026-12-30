import 'dart:math' as math;

import 'package:dio/dio.dart';
import 'package:ming_store/core/error/app_exception.dart';
import 'package:ming_store/core/network/dio_error_mapper.dart';
import 'package:ming_store/core/translation/response_path_resolver.dart';
import 'package:ming_store/core/translation/translation_models.dart';

/// 把文本按空行切块，每块不超过 [maxChars] 个字符。
///
/// LLM 的上下文与单次输出长度都有限，超长 README 必须分块；先按空行合并相邻段落，
/// 仍超长再按行、最后才按字符硬切（硬切时避开占位符与代理对，保证能还原）。
List<String> splitTranslationChunks(
  String text, {
  int maxChars = OpenAiCompatibleTranslator.defaultMaxChunkChars,
}) {
  if (text.isEmpty) return const <String>[];
  final chunks = <String>[];
  var current = StringBuffer();
  for (final block in text.split(RegExp(r'\n[ \t]*\n'))) {
    if (block.trim().isEmpty) continue;
    final pieces = block.length <= maxChars
        ? <String>[block]
        : _splitLongBlock(block, maxChars);
    for (final piece in pieces) {
      if (current.isEmpty) {
        current.write(piece);
      } else if (current.length + 2 + piece.length <= maxChars) {
        current.write('\n\n');
        current.write(piece);
      } else {
        chunks.add(current.toString());
        current = StringBuffer(piece);
      }
    }
  }
  if (current.isNotEmpty) chunks.add(current.toString());
  return chunks;
}

List<String> _splitLongBlock(String block, int maxChars) {
  final pieces = <String>[];
  var current = StringBuffer();
  for (final line in block.split('\n')) {
    final parts = line.length <= maxChars
        ? <String>[line]
        : _hardSplit(line, maxChars);
    for (final part in parts) {
      if (current.isEmpty) {
        current.write(part);
      } else if (current.length + 1 + part.length <= maxChars) {
        current.write('\n');
        current.write(part);
      } else {
        pieces.add(current.toString());
        current = StringBuffer(part);
      }
    }
  }
  if (current.isNotEmpty) pieces.add(current.toString());
  return pieces;
}

List<String> _hardSplit(String line, int maxChars) {
  final parts = <String>[];
  var start = 0;
  while (start < line.length) {
    var end = math.min(start + maxChars, line.length);
    if (end < line.length) end = _safeCut(line, start, end);
    parts.add(line.substring(start, end));
    start = end;
  }
  return parts;
}

/// 调整切点，避免把 `⟦MSn⟧` 占位符或 UTF-16 代理对从中间切断。
int _safeCut(String line, int start, int end) {
  var cut = end;
  final last = line.codeUnitAt(cut - 1);
  if (last >= 0xD800 && last <= 0xDBFF) {
    // 切点落在代理对中间：高代理就是本段首字符时向后多取一个单元，否则向前退一格。
    return cut == start ? cut + 1 : cut - 1;
  }
  // 切点之前最近的 ⟦ 若尚未闭合，说明切点落在占位符内部。
  final open = line.lastIndexOf('⟦', cut - 1);
  if (open >= start) {
    final close = line.indexOf('⟧', open);
    if (close < 0 || close >= cut) {
      // 占位符从本段开头起：向后移到闭括号之后，宁可略微超出上限也不切断。
      if (open > start) return open;
      if (close >= 0) return close + 1;
    }
  }
  return cut;
}

/// OpenAI-compatible `/chat/completions` 翻译实现（DeepSeek 等供应商通用）。
class OpenAiCompatibleTranslator extends TranslationService {
  OpenAiCompatibleTranslator({
    required Dio dio,
    int maxChunkChars = defaultMaxChunkChars,
  }) : _dio = dio,
       _maxChunkChars = maxChunkChars;

  static const int defaultMaxChunkChars = 3000;

  /// 较低的温度让模型更倾向于逐句忠实翻译，而不是改写。
  static const double temperature = 0.2;

  static const String rejectedMessage = '翻译供应商拒绝了请求，请检查 API Key';
  static const String rateLimitedMessage = '翻译请求过于频繁，请稍后重试';
  static const String badResponseMessage = '翻译供应商响应格式不正确，请检查响应路径设置';
  static const String emptyResponseMessage = '翻译供应商返回了空结果';

  final Dio _dio;
  final int _maxChunkChars;

  @override
  Future<String> translate({
    required TranslationProviderConfig provider,
    required String text,
    required String targetLanguage,
  }) async {
    final chunks = splitTranslationChunks(text, maxChars: _maxChunkChars);
    final results = <String>[];
    for (final chunk in chunks) {
      results.add(await _translateChunk(provider, chunk, targetLanguage));
    }
    return results.join('\n\n');
  }

  Future<String> _translateChunk(
    TranslationProviderConfig provider,
    String chunk,
    String targetLanguage,
  ) async {
    final response = await _request(
      provider,
      body: <String, Object?>{
        'model': provider.model,
        'temperature': temperature,
        'messages': <Map<String, String>>[
          <String, String>{
            'role': 'system',
            // 没有占位符的片段（如仓库简介）不提占位符，避免模型凭空输出 ⟦MS0⟧。
            'content': systemPrompt(
              targetLanguage,
              placeholders: chunk.contains('⟦'),
            ),
          },
          <String, String>{'role': 'user', 'content': chunk},
        ],
      },
    );
    final content = resolveResponsePath(response.data, provider.responsePath);
    if (content is! String) {
      throw TranslationException(
        userMessage: badResponseMessage,
        providerId: provider.id,
      );
    }
    final trimmed = content.trim();
    if (trimmed.isEmpty) {
      throw TranslationException(
        userMessage: emptyResponseMessage,
        providerId: provider.id,
      );
    }
    return _unwrapCodeFence(trimmed);
  }

  Future<Response<Object?>> _request(
    TranslationProviderConfig provider, {
    required Map<String, Object?> body,
  }) async {
    try {
      return await _dio.post<Object?>(
        provider.baseUrl,
        data: body,
        options: Options(headers: _headers(provider)),
      );
    } on DioException catch (e) {
      throw _mapError(e, provider);
    }
  }

  /// 用户配置的额外请求头放在最后，允许覆盖默认的鉴权与内容类型。
  Map<String, Object> _headers(TranslationProviderConfig provider) =>
      <String, Object>{
        'Authorization': 'Bearer ${provider.apiKey}',
        'Content-Type': Headers.jsonContentType,
        ...provider.extraHeaders,
      };

  AppException _mapError(DioException e, TranslationProviderConfig provider) {
    final transport = mapDioTransportError(e);
    if (transport != null) return transport;
    final status = e.response?.statusCode;
    if (status == 401 || status == 403) {
      return TranslationException(
        userMessage: rejectedMessage,
        providerId: provider.id,
        cause: e,
        stackTrace: e.stackTrace,
      );
    }
    if (status == 429) {
      return TranslationException(
        userMessage: rateLimitedMessage,
        providerId: provider.id,
        cause: e,
        stackTrace: e.stackTrace,
      );
    }
    return TranslationException(
      providerId: provider.id,
      cause: e,
      stackTrace: e.stackTrace,
    );
  }

  /// [placeholders] 为 false 时（片段中没有任何占位符）不提占位符要求。
  static String systemPrompt(String targetLanguage, {bool placeholders = true}) {
    final preserved = placeholders ? '形如 ⟦MS0⟧ 的占位符、' : '';
    final keep = placeholders ? '不要翻译或改写占位符，' : '';
    return '你是一名专业的技术文档翻译。请把用户给出的 Markdown 文本翻译成'
        '${languageName(targetLanguage)}。'
        '只翻译自然语言文字；${preserved}换行、列表符号、表格竖线、标题井号'
        '必须原样保留，${keep}不要输出任何解释或额外内容。';
  }

  static String languageName(String code) => switch (code.trim().toLowerCase()) {
    'zh' || 'zh-cn' || 'zh-hans' => '简体中文',
    'zh-tw' || 'zh-hant' || 'zh-hk' => '繁體中文',
    'en' => '英文',
    'ja' => '日文',
    'ko' => '韩文',
    'fr' => '法文',
    'de' => '德文',
    'es' => '西班牙文',
    'ru' => '俄文',
    _ => code,
  };

  /// 模型有时会把整段译文包进代码围栏，这会破坏 Markdown 结构，需要去掉外层围栏。
  static String _unwrapCodeFence(String text) {
    final match = _wrappedFence.firstMatch(text);
    return match == null ? text : match.group(2)!;
  }

  static final RegExp _wrappedFence = RegExp(
    r'^(`{3,}|~{3,})[^\n]*\n([\s\S]*)\n\1$',
  );
}
