import 'dart:io';

import 'package:crypto/crypto.dart';

import 'package:ming_store/core/download/l10n/download_strings.dart';
import 'package:ming_store/core/error/app_exception.dart';

/// 流式读取文件时的分块大小：64KB 足以摊薄系统调用开销，又不会占用过多内存。
const int hashChunkSize = 64 * 1024;

/// 收集分块哈希计算结束时产出的摘要。
class _DigestCollector implements Sink<Digest> {
  Digest? digest;

  @override
  void add(Digest data) {
    digest = data;
  }

  @override
  void close() {}
}

/// 计算文件的 SHA-256（小写十六进制），以分块方式流式读取，不把整个文件载入内存。
///
/// 每块读取之间会让出事件循环，因此在主 isolate 上计算大文件也不会长时间阻塞 UI。
/// 文件不存在或无法读取时抛出 [FileSystemException]。
Future<String> sha256OfFile(String path) async {
  final collector = _DigestCollector();
  final sink = sha256.startChunkedConversion(collector);
  final handle = await File(path).open();
  try {
    while (true) {
      final chunk = await handle.read(hashChunkSize);
      if (chunk.isEmpty) break;
      sink.add(chunk);
    }
    sink.close();
  } finally {
    await handle.close();
  }
  final digest = collector.digest;
  if (digest == null) {
    throw StorageException(userMessage: DownloadStrings.hashComputeFailed, cause: path);
  }
  return digest.toString();
}

/// 计算字节内容的 SHA-256（小写十六进制）。
String sha256OfBytes(List<int> bytes) => sha256.convert(bytes).toString();

/// 校验文件 SHA-256 是否与 [expectedSha256] 一致（不区分大小写与首尾空白）。
///
/// 不匹配时抛出 [HashMismatchException]；文件不存在或无法读取时抛出 [FileSystemException]。
Future<bool> verifyFile(String path, String expectedSha256) async {
  final actual = await sha256OfFile(path);
  if (!hashEquals(actual, expectedSha256)) {
    throw HashMismatchException(expected: expectedSha256.trim(), actual: actual);
  }
  return true;
}

/// 比较两个十六进制哈希值是否相同（忽略大小写与首尾空白）。
bool hashEquals(String a, String b) =>
    a.trim().toLowerCase() == b.trim().toLowerCase();

/// 把 SHA-256 摘要缩短为用于界面展示的前缀。
String shortSha256(String sha256, {int length = 12}) {
  if (sha256.length <= length) return sha256;
  return sha256.substring(0, length);
}
