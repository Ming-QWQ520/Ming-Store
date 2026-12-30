import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// 下载文件的落盘位置与命名规则。
///
/// 文件统一存放在应用专属目录下的 [subDirectory] 子目录，与 background_downloader
/// 的 `BaseDirectory.applicationDocuments` + `directory: 'downloads'` 对应，
/// 因此这里算出的路径就是下载器真正写入的路径。
class DownloadStorage {
  const DownloadStorage({required this.baseDirectory});

  /// 应用专属目录（Android 上为 path_provider 的 documents 目录）。
  final String baseDirectory;

  /// 下载子目录名。
  static const String subDirectory = 'downloads';

  /// 本地文件名允许的最大长度（留出扩展名与哈希后缀的余量）。
  static const int maxFileNameLength = 160;

  /// 下载目录的完整路径。
  String get directory => p.join(baseDirectory, subDirectory);

  /// 指定本地文件名对应的完整路径。
  String pathFor(String localFileName) => p.join(directory, localFileName);

  /// 解析路径对应的本地文件名；不属于下载目录时返回 null。
  String? localFileNameOf(String path) {
    final dir = directory;
    if (!p.isWithin(dir, path)) return null;
    return p.relative(path, from: dir);
  }

  /// 生成本地存储文件名：`owner_repo[_tag]_fileName`。
  ///
  /// 带上 Release tag 是为了更新时新版本不会覆盖旧版本文件：旧版本的 APK 在
  /// 新版本校验通过前仍然可用，校验失败时“放弃”只会清掉新下载的残留文件。
  static String storageFileName({
    required String owner,
    required String repo,
    required String releaseTag,
    required String fileName,
  }) {
    final prefix = [
      owner,
      repo,
      if (releaseTag.isNotEmpty) releaseTag,
    ].where((part) => part.isNotEmpty).map(sanitize).join('_');
    final name = sanitize(fileName);
    if (prefix.isEmpty) return _limit(name, fileName);
    return _limit('${prefix}_$name', '$owner/$repo/$releaseTag/$fileName');
  }

  /// 在文件名的扩展名之前追加短哈希，用于区分清洗后同名的不同来源。
  static String withShortHash(String localFileName, String key) {
    final hash = shortHash(key);
    final extension = p.extension(localFileName);
    final stem = localFileName.substring(
      0,
      localFileName.length - extension.length,
    );
    return '${stem}_$hash$extension';
  }

  /// 取字符串 SHA-256 的前 8 位作为短哈希。
  static String shortHash(String key) =>
      sha256.convert(utf8.encode(key)).toString().substring(0, 8);

  /// 去掉路径分隔符、控制字符与 Windows 非法字符，并处理结尾的点/空格。
  ///
  /// background_downloader 在构造 [Task] 时会校验文件名合法性，这里保证清洗结果
  /// 一定能通过校验。
  static String sanitize(String name) {
    var cleaned = name
        .replaceAll(RegExp(r'[/\\]'), '_')
        .replaceAll(RegExp(r'[:<>"|?*\x00-\x1F\x7F]'), '')
        .replaceAll(RegExp(r'[. ]+$'), '')
        .trim();
    if (cleaned.isEmpty || cleaned == '.' || cleaned == '..') {
      cleaned = 'file';
    }
    // CON / PRN / AUX / NUL / COM1-9 / LPT1-9 在部分文件系统上是保留名
    if (RegExp(r'^(con|prn|aux|nul|com[1-9]|lpt[1-9])(\.|$)', caseSensitive: false)
        .hasMatch(cleaned)) {
      cleaned = '_$cleaned';
    }
    return cleaned;
  }

  static String _limit(String name, String key) {
    if (name.length <= maxFileNameLength) return name;
    return withShortHash(
      name.substring(0, maxFileNameLength),
      '$key#${name.length}',
    );
  }

  /// 解析平台的下载目录；需要 path_provider 插件可用。
  static Future<DownloadStorage> platform() async {
    final documents = await getApplicationDocumentsDirectory();
    await Directory(p.join(documents.path, subDirectory)).create(recursive: true);
    return DownloadStorage(baseDirectory: documents.path);
  }
}

/// 下载目录提供者：测试中可覆盖为临时目录。
final downloadStorageProvider = FutureProvider<DownloadStorage>((ref) {
  return DownloadStorage.platform();
});
