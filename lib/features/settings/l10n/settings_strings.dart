/// 设置模块的中文文案。
abstract final class SettingsStrings {
  static const String title = '设置';

  // ---- 分组 ----
  static const String appearance = '外观';
  static const String network = '网络';
  static const String download = '下载';
  static const String translation = '翻译';
  static const String about = '关于';

  // ---- 外观 ----
  static const String themeMode = '主题模式';
  static const String seedColor = '主题色';
  static const String liquidGlass = '液态玻璃';
  static const String liquidGlassNone = '无';
  static const String liquidGlassStandard = '标准';
  static const String liquidGlassUltra = '极致';

  // ---- 网络 ----
  static const String useGhProxy = '使用 gh-proxy 加速';
  static const String useGhProxyDescription = '通过 gh-proxy.com 加速访问 GitHub 资源与下载';
  static const String ghProxyDocsUrl = 'https://gh-proxy.com/docs/github-accelerator';
  static const String ghProxyDocs = '查看加速说明';
  static const String githubToken = 'GitHub 令牌';
  static const String githubTokenDescription = '可选，用于提高 API 请求配额；仅保存在本机';
  static const String githubTokenNotSet = '未设置';
  static const String githubTokenSet = '已设置';
  static const String githubTokenHint = 'ghp_...';

  // ---- 下载 ----
  static const String dynamicIsland = '灵动岛';
  static const String dynamicIslandDescription = '下载进行中在顶部显示胶囊进度提示';
  static const String feedPageSize = '首页每次加载数量';
  static String feedPageSizeValue(int size) => '每次 $size 个';

  // ---- 翻译 ----
  static const String autoTranslate = '自动翻译项目描述';
  static const String autoTranslateDescription = '浏览时自动把项目简介翻译为中文';
  static const String preferTranslatedReadme = 'README 默认显示译文';
  static const String preferTranslatedReadmeDescription = '进入详情页时优先展示翻译后的内容';
  static const String translationProviders = '翻译供应商';
  static const String translationProvidersDescription = '配置 OpenAI 兼容的翻译服务';
  static const String keyConfigured = '已配置 Key';
  static const String keyMissing = '未配置 Key';

  // ---- 关于 ----
  static const String version = '版本';
  static const String versionUnknown = '未知';
  static const String license = '开源协议';
  static const String licenseName = 'GPL-3.0';
  static const String licenseUrl =
      'https://github.com/Ming-QWQ520/Ming-Store/blob/main/LICENSE';
  static const String acknowledgements = '致谢';
  static const String ackKomiStore = 'komi-store';
  static const String ackKomiStoreDescription = '产品思路参考：发现、浏览、下载与管理';
  static const String ackFlClash = 'FlClash';
  static const String ackFlClashDescription = 'UI 设计、悬浮导航栏、设置样式与液态玻璃效果参照';
  static const String ackPrismUi = 'prism_ui';
  static const String ackPrismUiDescription = 'iOS 风格 Flutter 组件库（液态玻璃、悬浮导航栏）';
  static const String komiStoreUrl = 'https://github.com/komi-store/komi-store';
  static const String flclashUrl = 'https://github.com/concord-net/FlClash';
  static const String prismUiUrl = 'https://github.com/chen08209/prism_ui';

  // ---- 翻译供应商列表页 ----
  static const String providerListTitle = '翻译供应商';
  static const String addProvider = '添加供应商';
  static const String currentProvider = '当前使用';
  static const String setActiveProvider = '设为当前';
  static const String configured = '已配置';
  static const String notConfigured = '未配置';
  static const String deleteProviderTitle = '删除供应商';
  static String deleteProviderMessage(String name) => '确定删除「$name」吗？此操作不可撤销。';
  static const String lastProviderHint = '至少需要保留一个翻译供应商';
  static const String providerDeleted = '已删除供应商';
  static const String providerSetActive = '已切换当前供应商';

  // ---- 翻译供应商编辑页 ----
  static const String editProviderTitle = '编辑供应商';
  static const String newProviderTitle = '新建供应商';
  static const String providerName = '名称';
  static const String providerNameHint = '例如 OpenAI';
  static const String baseUrl = 'Base URL';
  static const String baseUrlHint = 'https://api.example.com/v1/chat/completions';
  static const String apiKey = 'API Key';
  static const String apiKeyHint = 'sk-...';
  static const String model = '模型';
  static const String modelHint = '例如 gpt-4o-mini';
  static const String extraHeaders = '额外请求头';
  static const String extraHeadersHint = '每行一个，格式 Key: Value';
  static String extraHeadersInvalid(int line) => '第 $line 行格式错误，应为 Key: Value';
  static const String responsePath = '响应路径';
  static const String responsePathHint = 'choices[0].message.content';
  static const String builtInProviderHint = '内置供应商只能修改 API Key 与模型';
  static const String nameRequired = '请输入名称';
  static const String baseUrlRequired = '请输入 Base URL';
  static const String baseUrlInvalid = 'Base URL 必须以 http:// 或 https:// 开头';
  static const String modelRequired = '请输入模型名称';
  static const String providerSaved = '已保存供应商';
  static const String saveFailed = '保存失败';
}
