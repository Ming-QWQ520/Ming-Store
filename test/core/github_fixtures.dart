import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ming_store/core/error/app_exception.dart';

/// 最小可解析的仓库 JSON（搜索 / 详情接口共用结构）。
Map<String, Object?> repoJson(int id) => <String, Object?>{
  'id': id,
  'name': 'repo$id',
  'full_name': 'owner/repo$id',
  'owner': const <String, Object?>{'login': 'owner', 'type': 'User'},
  'stargazers_count': id * 10,
  'html_url': 'https://github.com/owner/repo$id',
};

List<Object?> reposJson(int count) => List<Object?>.generate(
  count,
  repoJson,
  growable: false,
);

/// `/search/repositories` 的响应体；[totalCount] 缺省等于条目数。
Map<String, Object?> searchResult(List<Object?> items, {int? totalCount}) =>
    <String, Object?>{
      'total_count': totalCount ?? items.length,
      'incomplete_results': false,
      'items': items,
    };

/// GitHub 把 base64 内容按 60 字符换行，这里模拟同样的格式。
String wrappedBase64(String text) {
  final encoded = base64Encode(utf8.encode(text));
  final buffer = StringBuffer();
  for (var i = 0; i < encoded.length; i += 60) {
    final end = i + 60 > encoded.length ? encoded.length : i + 60;
    buffer.writeln(encoded.substring(i, end));
  }
  return buffer.toString();
}

/// 执行预期抛出 [AppException] 的操作并返回该异常。
Future<AppException> captureAppException(Future<Object?> Function() action) async {
  try {
    await action();
  } on AppException catch (e) {
    return e;
  }
  fail('预期抛出 AppException');
}
