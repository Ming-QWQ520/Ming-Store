/// 数值 / 容量 / 时长的本地化格式化（纯函数，无 Flutter 依赖，便于单元测试）。
library;

/// 两位补零。
String _two(int value) => value.toString().padLeft(2, '0');

/// `yyyy-MM-dd`（GitHub 搜索接口要求的日期格式，也是超过 30 天时的展示格式）。
String formatDate(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${_two(date.month)}-${_two(date.day)}';

String _trimZero(String text) => text.endsWith('.0') ? text.substring(0, text.length - 2) : text;

/// 字节数 → `1.2 MB`（1024 进制；负数按 0 处理）。
String formatBytes(int bytes) => _formatUnits(bytes < 0 ? 0.0 : bytes.toDouble());

/// 下载速度 → `1.2 MB/s`。
String formatSpeed(double bytesPerSecond) {
  final value = bytesPerSecond.isNaN || bytesPerSecond.isNegative
      ? 0.0
      : bytesPerSecond;
  return '${_formatUnits(value)}/s';
}

String _formatUnits(double value) {
  const units = <String>['B', 'KB', 'MB', 'GB', 'TB', 'PB'];
  var current = value;
  var unit = 0;
  while (current >= 1024 && unit < units.length - 1) {
    current /= 1024;
    unit++;
  }
  if (unit == 0) return '${current.toInt()} B';
  return '${_trimZero(current.toStringAsFixed(1))} ${units[unit]}';
}

/// Star / Fork 等计数 → `12.3k` / `1.2M` / `3B`，与 GitHub 展示习惯一致。
String formatCount(int count) {
  if (count < 1000) return '$count';
  return _compact(count.toDouble());
}

String _compact(double value) {
  if (value >= 1e9) return '${_trimZero((value / 1e9).toStringAsFixed(1))}B';
  if (value >= 1e6) return '${_trimZero((value / 1e6).toStringAsFixed(1))}M';
  return '${_trimZero((value / 1e3).toStringAsFixed(1))}k';
}

/// 相对时间：刚刚 / 3 分钟前 / 2 小时前 / 3 天前，超过 30 天显示 `yyyy-MM-dd`。
///
/// [now] 可注入以便测试；未来时间（设备时钟偏差）按「刚刚」处理，避免出现负数。
String formatRelativeTime(DateTime? time, {DateTime? now}) {
  if (time == null) return '';
  final current = now ?? DateTime.now();
  final elapsed = current.difference(time);
  if (elapsed.inSeconds < 60) return '刚刚';
  if (elapsed.inMinutes < 60) return '${elapsed.inMinutes} 分钟前';
  if (elapsed.inHours < 24) return '${elapsed.inHours} 小时前';
  if (elapsed.inDays <= 30) return '${elapsed.inDays} 天前';
  return formatDate(time);
}

/// 时长 → `1m20s`；为零的高位单位省略（`Duration(minutes: 2)` → `2m`）。
String formatDuration(Duration duration) {
  if (duration.isNegative) return '0s';
  final hours = duration.inHours;
  final minutes = duration.inMinutes % 60;
  final seconds = duration.inSeconds % 60;
  final buffer = StringBuffer();
  if (hours > 0) buffer.write('${hours}h');
  if (minutes > 0) buffer.write('${minutes}m');
  if (seconds > 0 || buffer.isEmpty) buffer.write('${seconds}s');
  return buffer.toString();
}
