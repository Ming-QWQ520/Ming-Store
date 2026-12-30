import 'package:flutter/widgets.dart';
// TextInputAction 只由 services 导出（widgets.dart 仅再导出 TextInputType）。
import 'package:flutter/services.dart' show TextInputAction;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:uuid/uuid.dart';

import 'package:ming_store/app/router/route_paths.dart';
import 'package:ming_store/app/theme/app_glyphs.dart';
import 'package:ming_store/core/error/app_exception.dart';
import 'package:ming_store/core/providers/app_settings.dart';
import 'package:ming_store/core/translation/translation_models.dart';
import 'package:ming_store/core/translation/translation_providers_notifier.dart';
import 'package:ming_store/shared/l10n/common_strings.dart';
import 'package:ming_store/features/settings/l10n/settings_strings.dart';
import 'package:ming_store/features/settings/presentation/settings_actions.dart';
import 'package:ming_store/features/settings/presentation/settings_scaffold.dart';

/// 新建供应商时的 OpenAI-compatible 模板。
TranslationProviderConfig newProviderTemplate() => TranslationProviderConfig(
  id: const Uuid().v4(),
  name: 'OpenAI',
  baseUrl: 'https://api.openai.com/v1/chat/completions',
  apiKey: '',
  model: 'gpt-4o-mini',
);

/// 解析“每行一个 `Key: Value`”的额外请求头；返回解析结果与第一行格式错误的行号。
({Map<String, String> headers, int? invalidLine}) parseExtraHeaders(String raw) {
  final headers = <String, String>{};
  final lines = raw.split('\n');
  for (final (index, line) in lines.indexed) {
    final trimmed = line.trim();
    if (trimmed.isEmpty) continue;
    final separator = trimmed.indexOf(':');
    if (separator <= 0) {
      return (headers: headers, invalidLine: index + 1);
    }
    final key = trimmed.substring(0, separator).trim();
    if (key.isEmpty) {
      return (headers: headers, invalidLine: index + 1);
    }
    headers[key] = trimmed.substring(separator + 1).trim();
  }
  return (headers: headers, invalidLine: null);
}

/// 翻译供应商编辑页：新建（默认 OpenAI-compatible 模板）或编辑已有配置。
///
/// 内置 DeepSeek 条目只允许修改 API Key 与模型，其余字段锁定，任何条目的 id 都不可更改。
class TranslationProviderEditPage extends ConsumerWidget {
  const TranslationProviderEditPage({super.key, required this.providerId});

  final String? providerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final providers = ref.watch(translationProvidersProvider);
    final existing = _findById(providers, providerId);
    final initial = existing ??
        (providerId == AppSettings.deepSeekProviderId
            ? TranslationProviderConfig.deepSeek()
            : newProviderTemplate());
    return SettingsScaffold(
      title: existing == null
          ? SettingsStrings.newProviderTitle
          : SettingsStrings.editProviderTitle,
      sections: <Widget>[
        _EditForm(
          initial: initial,
          isNew: existing == null,
          isBuiltIn: initial.id == AppSettings.deepSeekProviderId,
        ),
      ],
    );
  }

  static TranslationProviderConfig? _findById(
    List<TranslationProviderConfig> providers,
    String? id,
  ) {
    if (id == null) return null;
    for (final provider in providers) {
      if (provider.id == id) return provider;
    }
    return null;
  }
}

class _EditForm extends ConsumerStatefulWidget {
  const _EditForm({
    required this.initial,
    required this.isNew,
    required this.isBuiltIn,
  });

  final TranslationProviderConfig initial;
  final bool isNew;
  final bool isBuiltIn;

  @override
  ConsumerState<_EditForm> createState() => _EditFormState();
}

class _EditFormState extends ConsumerState<_EditForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name = TextEditingController(text: widget.initial.name);
  late final TextEditingController _baseUrl = TextEditingController(text: widget.initial.baseUrl);
  late final TextEditingController _apiKey = TextEditingController(text: widget.initial.apiKey);
  late final TextEditingController _model = TextEditingController(text: widget.initial.model);
  late final TextEditingController _headers = TextEditingController(
    text: widget.initial.extraHeaders.entries.map((e) => '${e.key}: ${e.value}').join('\n'),
  );
  late final TextEditingController _responsePath = TextEditingController(
    text: widget.initial.responsePath,
  );

  @override
  void dispose() {
    _name.dispose();
    _baseUrl.dispose();
    _apiKey.dispose();
    _model.dispose();
    _headers.dispose();
    _responsePath.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final parsed = parseExtraHeaders(_headers.text);
    final responsePath = _responsePath.text.trim();
    final config = TranslationProviderConfig(
      id: widget.initial.id,
      name: _name.text.trim(),
      baseUrl: _baseUrl.text.trim(),
      apiKey: _apiKey.text.trim(),
      model: _model.text.trim(),
      extraHeaders: parsed.headers,
      responsePath: responsePath.isEmpty
          ? TranslationProviderConfig.defaultResponsePath
          : responsePath,
    );
    try {
      await ref.read(translationProvidersProvider.notifier).upsert(config);
      if (!mounted) return;
      showBanner(context, SettingsStrings.providerSaved);
      _leaveAfterSave(context);
    } on AppException catch (error, stackTrace) {
      debugPrint('保存翻译供应商失败: $error\n$stackTrace');
      if (mounted) showBanner(context, error.userMessage, level: BannerLevel.error);
    }
  }

  /// 保存成功后离开编辑页：从列表推入时返回上一页；直接打开编辑页（没有上一页，
  /// 此时 `context.pop()` 会抛出 GoError）则跳转到供应商列表；不在 GoRouter 下时
  /// 交给最近的 Navigator 处理。
  static void _leaveAfterSave(BuildContext context) {
    final GoRouter? router = GoRouter.maybeOf(context);
    if (router == null) {
      Navigator.maybeOf(context)?.maybePop();
      return;
    }
    if (router.canPop()) {
      router.pop();
    } else {
      router.go(RoutePaths.translationProviders);
    }
  }

  String? _required(String? value, String message) =>
      value == null || value.trim().isEmpty ? message : null;

  @override
  Widget build(BuildContext context) {
    final locked = widget.isBuiltIn;
    return Padding(
      padding: context.listInsets.page(top: infoSectionContentGap),
      child: FilledInputTheme(
        child: Form(
          key: _formKey,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (locked)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    SettingsStrings.builtInProviderHint,
                    style: context.listSubtitleStyle,
                  ),
                ),
              TextFormField(
                controller: _name,
                enabled: !locked,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(hintText: SettingsStrings.providerNameHint),
                validator: (value) => _required(value, SettingsStrings.nameRequired),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _baseUrl,
                enabled: !locked,
                keyboardType: TextInputType.url,
                autocorrect: false,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(hintText: SettingsStrings.baseUrlHint),
                validator: (value) {
                  final text = value?.trim() ?? '';
                  if (text.isEmpty) return SettingsStrings.baseUrlRequired;
                  if (!text.startsWith('http://') && !text.startsWith('https://')) {
                    return SettingsStrings.baseUrlInvalid;
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              SecretTextFormField(
                controller: _apiKey,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(hintText: SettingsStrings.apiKeyHint),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _model,
                textInputAction: TextInputAction.next,
                autocorrect: false,
                decoration: const InputDecoration(hintText: SettingsStrings.modelHint),
                validator: (value) => _required(value, SettingsStrings.modelRequired),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _headers,
                enabled: !locked,
                keyboardType: TextInputType.multiline,
                maxLines: 3,
                minLines: 2,
                decoration: const InputDecoration(hintText: SettingsStrings.extraHeadersHint),
                validator: (value) {
                  final invalidLine = parseExtraHeaders(value ?? '').invalidLine;
                  return invalidLine == null
                      ? null
                      : SettingsStrings.extraHeadersInvalid(invalidLine);
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _responsePath,
                enabled: !locked,
                autocorrect: false,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _save(),
                decoration: const InputDecoration(hintText: SettingsStrings.responsePathHint),
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: _save,
                icon: const GlyphIcon(AppGlyphs.check, fill: 1),
                label: const Text(CommonStrings.save),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
