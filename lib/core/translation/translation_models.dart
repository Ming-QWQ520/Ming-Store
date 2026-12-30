import 'dart:convert';

import 'package:crypto/crypto.dart';

/// 翻译供应商配置（OpenAI-compatible /chat/completions 格式）。
class TranslationProviderConfig {
  const TranslationProviderConfig({
    required this.id,
    required this.name,
    required this.baseUrl,
    required this.apiKey,
    required this.model,
    this.extraHeaders = const <String, String>{},
    this.responsePath = defaultResponsePath,
  });

  /// 默认内置的 DeepSeek 供应商（用户需自行填写 API Key）。
  factory TranslationProviderConfig.deepSeek() => const TranslationProviderConfig(
    id: 'deepseek',
    name: 'DeepSeek',
    baseUrl: 'https://api.deepseek.com/chat/completions',
    apiKey: '',
    model: 'deepseek-chat',
  );

  factory TranslationProviderConfig.fromJson(Map<String, Object?> json) =>
      TranslationProviderConfig(
        id: json['id'] as String? ?? '',
        name: json['name'] as String? ?? '',
        baseUrl: json['baseUrl'] as String? ?? '',
        apiKey: json['apiKey'] as String? ?? '',
        model: json['model'] as String? ?? '',
        extraHeaders: _stringMap(json['extraHeaders']),
        responsePath:
            json['responsePath'] as String? ?? defaultResponsePath,
      );

  static Map<String, String> _stringMap(Object? value) {
    if (value is! Map) return const <String, String>{};
    return value.map((k, v) => MapEntry(k.toString(), v?.toString() ?? ''));
  }

  /// 默认响应取值路径：choices[0].message.content。
  static const String defaultResponsePath = 'choices[0].message.content';

  final String id;
  final String name;
  final String baseUrl;
  final String apiKey;
  final String model;

  /// 可选的额外请求头。
  final Map<String, String> extraHeaders;

  /// 可选的响应路径映射，支持 `a.b[0].c` 形式。
  final String responsePath;

  bool get isConfigured => baseUrl.isNotEmpty && apiKey.isNotEmpty && model.isNotEmpty;

  Map<String, Object?> toJson() => <String, Object?>{
    'id': id,
    'name': name,
    'baseUrl': baseUrl,
    'apiKey': apiKey,
    'model': model,
    'extraHeaders': extraHeaders,
    'responsePath': responsePath,
  };

  TranslationProviderConfig copyWith({
    String? id,
    String? name,
    String? baseUrl,
    String? apiKey,
    String? model,
    Map<String, String>? extraHeaders,
    String? responsePath,
  }) => TranslationProviderConfig(
    id: id ?? this.id,
    name: name ?? this.name,
    baseUrl: baseUrl ?? this.baseUrl,
    apiKey: apiKey ?? this.apiKey,
    model: model ?? this.model,
    extraHeaders: extraHeaders ?? this.extraHeaders,
    responsePath: responsePath ?? this.responsePath,
  );

  @override
  bool operator ==(Object other) =>
      other is TranslationProviderConfig && other.toJson().toString() == toJson().toString();

  @override
  int get hashCode => toJson().toString().hashCode;
}

/// 翻译请求参数：作为 FutureProvider.family 的 key，用于缓存与自动去重。
class TranslationRequest {
  const TranslationRequest({
    required this.text,
    required this.providerId,
    this.targetLanguage = 'zh',
  });

  final String text;
  final String providerId;

  /// 目标语言代码，默认中文。
  final String targetLanguage;

  @override
  bool operator ==(Object other) =>
      other is TranslationRequest &&
      other.text == text &&
      other.providerId == providerId &&
      other.targetLanguage == targetLanguage;

  @override
  int get hashCode => Object.hash(text, providerId, targetLanguage);

  @override
  String toString() => 'TranslationRequest($targetLanguage, $providerId, ${text.length} chars)';
}

/// 翻译服务抽象：Data 层实现 DeepSeek / OpenAI-compatible 调用。
abstract class TranslationService {
  const TranslationService();

  /// 把 [text] 翻译为 [targetLanguage]，返回译文。
  /// 失败时抛出 [TranslationException]。
  Future<String> translate({
    required TranslationProviderConfig provider,
    required String text,
    required String targetLanguage,
  });
}

/// 翻译缓存键：由原文哈希 + 目标语言 + 供应商/模型 组成（SHA-256 十六进制）。
String translationCacheKey({
  required String text,
  required String targetLanguage,
  required String providerId,
  required String model,
}) {
  final raw = jsonEncode(<String, String>{
    'text': text,
    'target': targetLanguage,
    'provider': providerId,
    'model': model,
  });
  return sha256.convert(utf8.encode(raw)).toString();
}
