import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:ming_store/core/network/gh_proxy.dart';
import 'package:ming_store/core/network/github_models.dart';
import 'package:ming_store/core/providers/settings_provider.dart';

part 'release_checksums.g.dart';

/// 校验文件的最大体积：超过 1MB 的“校验文件”几乎一定是误判（如同名的大附件）。
const int maxChecksumAssetBytes = 1024 * 1024;

final RegExp _checksumNamePattern = RegExp(
  r'checksums|sha256sums|checksum|manifest\.sha256|hashes',
  caseSensitive: false,
);

/// 明显不是文本校验文件的扩展名。
const Set<String> _binaryExtensions = {
  '.apk',
  '.zip',
  '.gz',
  '.tar',
  '.exe',
  '.dmg',
  '.deb',
  '.rpm',
  '.7z',
  '.rar',
  '.img',
  '.bin',
};

/// 下载校验文件用的 HTTP 客户端；测试中可替换。
final releaseChecksumDioProvider = Provider<Dio>((ref) {
  return Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 15),
      responseType: ResponseType.plain,
      headers: const {'Accept': 'text/plain, */*'},
    ),
  );
});

/// 从 Release 的校验文件中解析出的 `{文件名: sha256}` 表；没有或解析失败时为空表。
///
/// 校验文件本身也经 gh-proxy 加速下载，不走 GitHubApi（它不是 API 资源）。
@riverpod
Future<Map<String, String>> releaseChecksums(Ref ref, ReleaseInfo release) async {
  final asset = pickChecksumAsset(release.assets);
  if (asset == null) {
    debugPrint('Release ${release.tagName} 未提供 SHA-256 校验文件，跳过哈希校验');
    return const <String, String>{};
  }
  final url = GhProxy.wrap(
    asset.downloadUrl,
    enabled: ref.read(useGhProxyProvider),
  );
  try {
    final text = await fetchChecksumsText(ref.read(releaseChecksumDioProvider), url);
    final checksums = parseChecksums(text);
    debugPrint('已解析 ${asset.name}：${checksums.length} 条 SHA-256 记录');
    return checksums;
  } on Exception catch (error) {
    // 校验值拿不到时返回空表，调用方会按“无需校验”继续下载
    debugPrint('下载校验文件 ${asset.name} 失败：$error');
    return const <String, String>{};
  }
}

/// 在 Release 资产中找出疑似 SHA-256 校验文件的资产。
ReleaseAsset? pickChecksumAsset(List<ReleaseAsset> assets) {
  for (final asset in assets) {
    final name = asset.name.toLowerCase();
    if (!_checksumNamePattern.hasMatch(name)) continue;
    if (_binaryExtensions.any(name.endsWith)) continue;
    if (asset.size >= maxChecksumAssetBytes) continue;
    if (asset.downloadUrl.isEmpty) continue;
    return asset;
  }
  return null;
}

/// 下载校验文件文本；超过 [maxChecksumAssetBytes] 时视为误判并放弃。
Future<String> fetchChecksumsText(Dio dio, String url) async {
  final response = await dio.get<String>(url);
  final text = response.data ?? '';
  if (text.length > maxChecksumAssetBytes) {
    throw const FormatException('校验文件过大');
  }
  return text;
}

/// 解析 `sha256sum` 格式的校验文件。
///
/// 支持的行格式：`<hex>  <filename>` 与 `<hex> *<filename>`（二进制模式标记）；
/// 文件名或哈希值开头多余的 `./` 都会被去掉；空行、注释行与格式不符的行会被忽略。
Map<String, String> parseChecksums(String text) {
  final pattern = RegExp(r'^\s*(?:\./)?([0-9A-Fa-f]{64})\s+\*?(.+?)\s*$');
  final result = <String, String>{};
  for (final line in text.split(RegExp(r'\r?\n'))) {
    final match = pattern.firstMatch(line);
    if (match == null) continue;
    final hash = match.group(1)!.toLowerCase();
    var name = match.group(2)!.trim();
    if (name.startsWith('./')) name = name.substring(2);
    if (name.isEmpty) continue;
    result[name] = hash;
  }
  return result;
}
