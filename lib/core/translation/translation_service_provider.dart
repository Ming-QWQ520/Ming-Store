import 'package:dio/dio.dart';
import 'package:ming_store/core/network/logging_interceptor.dart';
import 'package:ming_store/core/translation/openai_compatible_translator.dart';
import 'package:ming_store/core/translation/translation_models.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'translation_service_provider.g.dart';

/// 翻译服务实现（OpenAI-compatible），与 GitHub 的 Dio 实例相互独立。
///
/// LLM 生成一段译文可能需要数十秒，接收超时要比 GitHub 接口宽松得多。
@Riverpod(keepAlive: true)
TranslationService translationService(Ref ref) {
  final client = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 90),
      contentType: Headers.jsonContentType,
    ),
  );
  client.interceptors.add(LoggingInterceptor());
  ref.onDispose(client.close);
  return OpenAiCompatibleTranslator(dio: client);
}
