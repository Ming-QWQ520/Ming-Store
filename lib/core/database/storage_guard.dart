import 'package:ming_store/core/error/app_exception.dart';

/// 把 sqflite 抛出的任意异常统一包装为 [StorageException]。
///
/// UI 层只认 [AppException]，这样数据库损坏、磁盘已满等错误都能得到可展示的文案，
/// 同时保留原始异常与堆栈用于排查。
Future<T> guardStorage<T>(Future<T> Function() action) async {
  try {
    return await action();
  } on AppException {
    rethrow;
  } on Object catch (e, s) {
    throw StorageException(cause: e, stackTrace: s);
  }
}

/// 本地表中的时间列统一使用 UTC ISO-8601 字符串，字典序即时间序，便于 `ORDER BY`。
String storageTimestamp(DateTime time) => time.toUtc().toIso8601String();
