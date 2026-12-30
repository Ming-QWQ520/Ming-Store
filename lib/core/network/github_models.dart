/// GitHub REST API 领域模型（显式类型解析，不向 UI 泄漏原始 JSON）。
///
/// 解析原则：字段缺失或类型不符时使用安全默认值，避免单个字段导致整页白屏。
/// 模型按主题拆分为多个 part 文件，对外仍统一通过本库导入。
library;

part 'github_repo_models.dart';
part 'github_issue_models.dart';
part 'github_actions_models.dart';
part 'github_commit_models.dart';
part 'github_content_models.dart';

Object? _at(Map<String, Object?> json, String key) => json[key];

String _str(Object? value, [String fallback = '']) {
  if (value is String) return value;
  if (value is num) return value.toString();
  if (value is bool) return value.toString();
  return fallback;
}

int _int(Object? value, [int fallback = 0]) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value) ?? fallback;
  return fallback;
}

bool _bool(Object? value, [bool fallback = false]) {
  if (value is bool) return value;
  return fallback;
}

DateTime? _date(Object? value) {
  if (value is String && value.isNotEmpty) return DateTime.tryParse(value);
  return null;
}

List<T> _list<T>(Object? value, T Function(Map<String, Object?>) fromJson) {
  if (value is! List) return <T>[];
  final result = <T>[];
  for (final item in value) {
    if (item is Map<String, Object?>) {
      result.add(fromJson(item));
    } else if (item is Map) {
      result.add(fromJson(Map<String, Object?>.from(item)));
    }
  }
  return result;
}

Map<String, Object?> _map(Object? value) {
  if (value is Map<String, Object?>) return value;
  if (value is Map) return Map<String, Object?>.from(value);
  return <String, Object?>{};
}
