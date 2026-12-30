/// gh-proxy.com 加速 URL 构造（唯一的默认加速通道）。
///
/// 规则：`https://gh-proxy.com/<原始 GitHub URL>`，
/// 例如 `https://gh-proxy.com/https://github.com/o/r/releases/download/v1/app.apk`。
abstract final class GhProxy {
  static const String prefix = 'https://gh-proxy.com/';

  /// gh-proxy.com 支持加速的 GitHub 域名。
  static const List<String> supportedHosts = <String>[
    'https://github.com/',
    'https://raw.githubusercontent.com/',
    'https://avatars.githubusercontent.com/',
    'https://objects.githubusercontent.com/',
    'https://gist.githubusercontent.com/',
  ];

  /// 判断是否为可被 gh-proxy 加速的 GitHub 资源地址。
  static bool isSupported(String url) {
    for (final host in supportedHosts) {
      if (url.startsWith(host)) return true;
    }
    return false;
  }

  /// 是否已经是 gh-proxy 地址。
  static bool isProxied(String url) => url.startsWith(prefix);

  /// 构造加速地址。
  ///
  /// [enabled] 为设置中的「使用 gh-proxy 加速」开关；关闭时原样返回。
  /// 非 GitHub 资源、已加速的地址原样返回。
  static String wrap(String url, {required bool enabled}) {
    if (!enabled || url.isEmpty) return url;
    if (isProxied(url) || !isSupported(url)) return url;
    return '$prefix$url';
  }

  /// 去掉 gh-proxy 前缀，得到原始地址（非加速地址原样返回）。
  static String unwrap(String url) {
    if (!isProxied(url)) return url;
    return url.substring(prefix.length);
  }
}
