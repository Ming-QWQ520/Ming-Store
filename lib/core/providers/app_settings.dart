import 'dart:convert';

/// 液态玻璃三档（完全对齐 FlClash 的 LiquidGlassMode）。
enum LiquidGlassTier {
  /// 无：关闭玻璃效果，导航栏退化为普通实色悬浮栏。
  none,

  /// 标准：整层雾面玻璃，无色散。
  standard,

  /// 极致：雾面 + 清晰底图混合，边缘色散/折射增强。
  ultra;

  String get label => switch (this) {
    LiquidGlassTier.none => '无',
    LiquidGlassTier.standard => '标准',
    LiquidGlassTier.ultra => '极致',
  };
}

/// 主题模式。
enum AppThemeMode {
  system,
  light,
  dark;

  String get label => switch (this) {
    AppThemeMode.system => '跟随系统',
    AppThemeMode.light => '浅色',
    AppThemeMode.dark => '深色',
  };
}

/// 全局设置（不可变对象，持久化到 SharedPreferences）。
class AppSettings {
  const AppSettings({
    required this.liquidGlassTier,
    required this.dynamicIslandEnabled,
    required this.useGhProxy,
    required this.autoTranslate,
    required this.preferTranslatedReadme,
    required this.activeTranslationProviderId,
    required this.themeMode,
    required this.seedColor,
    required this.feedPageSize,
    required this.githubToken,
  });

  /// SharedPreferences 中的存储键。
  static const String storageKey = 'ming_store_settings';

  /// 内置 DeepSeek 供应商的固定 ID。
  static const String deepSeekProviderId = 'deepseek';

  factory AppSettings.defaults() => const AppSettings(
    liquidGlassTier: LiquidGlassTier.standard,
    dynamicIslandEnabled: true,
    useGhProxy: true,
    autoTranslate: true,
    preferTranslatedReadme: true,
    activeTranslationProviderId: deepSeekProviderId,
    themeMode: AppThemeMode.system,
    seedColor: 0xFF2F6FED,
    feedPageSize: 15,
    githubToken: '',
  );

  factory AppSettings.fromJson(Map<String, Object?> json) {
    const d = AppSettings.defaults();
    return AppSettings(
      liquidGlassTier: _enumByName(
        LiquidGlassTier.values,
        json['liquidGlassTier'] as String?,
        d.liquidGlassTier,
      ),
      dynamicIslandEnabled:
          json['dynamicIslandEnabled'] as bool? ?? d.dynamicIslandEnabled,
      useGhProxy: json['useGhProxy'] as bool? ?? d.useGhProxy,
      autoTranslate: json['autoTranslate'] as bool? ?? d.autoTranslate,
      preferTranslatedReadme:
          json['preferTranslatedReadme'] as bool? ?? d.preferTranslatedReadme,
      activeTranslationProviderId:
          json['activeTranslationProviderId'] as String? ??
          d.activeTranslationProviderId,
      themeMode: _enumByName(
        AppThemeMode.values,
        json['themeMode'] as String?,
        d.themeMode,
      ),
      seedColor: (json['seedColor'] as num?)?.toInt() ?? d.seedColor,
      feedPageSize: (json['feedPageSize'] as num?)?.toInt() ?? d.feedPageSize,
      githubToken: json['githubToken'] as String? ?? d.githubToken,
    );
  }

  /// 从 SharedPreferences 读取的原始字符串解析；为空或损坏时返回默认值。
  static AppSettings fromJsonString(String? raw) {
    if (raw == null || raw.isEmpty) return AppSettings.defaults();
    try {
      return AppSettings.fromJson(
        jsonDecode(raw) as Map<String, Object?>,
      );
    } on FormatException {
      return AppSettings.defaults();
    } on TypeError {
      return AppSettings.defaults();
    }
  }

  final LiquidGlassTier liquidGlassTier;

  /// APP 内顶部灵动岛进度提示开关。
  final bool dynamicIslandEnabled;

  /// 是否使用 gh-proxy.com 加速（默认开启）。
  final bool useGhProxy;

  /// 自动翻译项目描述。
  final bool autoTranslate;

  /// 详情页默认展示译文（可随时切换原文）。
  final bool preferTranslatedReadme;

  /// 当前使用的翻译供应商 ID。
  final String activeTranslationProviderId;

  final AppThemeMode themeMode;

  /// 主题种子色（ARGB）。
  final int seedColor;

  /// 首页信息流每次加载条数（10–20）。
  final int feedPageSize;

  /// 可选的 GitHub 个人访问令牌（仅用于提高 API 配额，不写入任何仓库文件）。
  final String githubToken;

  Map<String, Object?> toJson() => <String, Object?>{
    'liquidGlassTier': liquidGlassTier.name,
    'dynamicIslandEnabled': dynamicIslandEnabled,
    'useGhProxy': useGhProxy,
    'autoTranslate': autoTranslate,
    'preferTranslatedReadme': preferTranslatedReadme,
    'activeTranslationProviderId': activeTranslationProviderId,
    'themeMode': themeMode.name,
    'seedColor': seedColor,
    'feedPageSize': feedPageSize,
    'githubToken': githubToken,
  };

  String toJsonString() => jsonEncode(toJson());

  AppSettings copyWith({
    LiquidGlassTier? liquidGlassTier,
    bool? dynamicIslandEnabled,
    bool? useGhProxy,
    bool? autoTranslate,
    bool? preferTranslatedReadme,
    String? activeTranslationProviderId,
    AppThemeMode? themeMode,
    int? seedColor,
    int? feedPageSize,
    String? githubToken,
  }) => AppSettings(
    liquidGlassTier: liquidGlassTier ?? this.liquidGlassTier,
    dynamicIslandEnabled: dynamicIslandEnabled ?? this.dynamicIslandEnabled,
    useGhProxy: useGhProxy ?? this.useGhProxy,
    autoTranslate: autoTranslate ?? this.autoTranslate,
    preferTranslatedReadme: preferTranslatedReadme ?? this.preferTranslatedReadme,
    activeTranslationProviderId:
        activeTranslationProviderId ?? this.activeTranslationProviderId,
    themeMode: themeMode ?? this.themeMode,
    seedColor: seedColor ?? this.seedColor,
    feedPageSize: feedPageSize ?? this.feedPageSize,
    githubToken: githubToken ?? this.githubToken,
  );

  @override
  bool operator ==(Object other) =>
      other is AppSettings && other.toJson().toString() == toJson().toString();

  @override
  int get hashCode => toJson().toString().hashCode;

  static T _enumByName<T extends Enum>(List<T> values, String? name, T fallback) {
    for (final value in values) {
      if (value.name == name) return value;
    }
    return fallback;
  }
}
