/// 按 `a.b[0].c` 形式的路径从解码后的 JSON 结构中取值。
///
/// 路径为空时返回原值；任一环节类型不符、键不存在、下标越界或语法不合法都返回 `null`，
/// 由调用方决定如何提示用户检查「响应路径」配置。
Object? resolveResponsePath(Object? data, String path) {
  final trimmed = path.trim();
  if (trimmed.isEmpty) return data;
  Object? current = data;
  for (final rawSegment in trimmed.split('.')) {
    if (rawSegment.trim().isEmpty) return null;
    final match = _segment.firstMatch(rawSegment);
    if (match == null) return null;
    final name = match.group(1) ?? '';
    if (name.isNotEmpty) {
      if (current is! Map || !current.containsKey(name)) return null;
      current = current[name];
    }
    for (final index in _indexes.allMatches(match.group(2) ?? '')) {
      final i = int.parse(index.group(1)!);
      if (current is! List || i >= current.length) return null;
      current = current[i];
    }
  }
  return current;
}

/// 一段 = 可选的字段名 + 零个或多个 `[n]`。
///
/// 响应路径由用户在设置页手工填写，因此对空白从宽：字段名与下标之间、相邻下标之间、
/// 括号内侧都允许出现空白（如 `list [ 0 ] [ 1 ]`），取值时一律忽略。
final RegExp _segment = RegExp(
  r'^\s*([^\[\]]*?)\s*((?:\[\s*\d+\s*\]\s*)*)$',
);
final RegExp _indexes = RegExp(r'\[\s*(\d+)\s*\]');
