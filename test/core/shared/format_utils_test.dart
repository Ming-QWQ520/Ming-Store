import 'package:flutter_test/flutter_test.dart';
import 'package:ming_store/shared/utils/format_utils.dart';

void main() {
  group('formatBytes', () {
    test('按 1024 进制换算并保留一位小数', () {
      expect(formatBytes(0), '0 B');
      expect(formatBytes(512), '512 B');
      expect(formatBytes(1023), '1023 B');
      expect(formatBytes(1024), '1 KB');
      expect(formatBytes(1536), '1.5 KB');
      expect(formatBytes(1234567), '1.2 MB');
      expect(formatBytes(3 * 1024 * 1024 * 1024), '3 GB');
      expect(formatBytes(1024 * 1024 * 1024 * 1024), '1 TB');
    });

    test('负数按 0 处理', () {
      expect(formatBytes(-10), '0 B');
    });
  });

  group('formatSpeed', () {
    test('带 /s 后缀', () {
      expect(formatSpeed(0), '0 B/s');
      expect(formatSpeed(512), '512 B/s');
      expect(formatSpeed(1536 * 1024), '1.5 MB/s');
      expect(formatSpeed(200 * 1024), '200 KB/s');
    });

    test('负数与 NaN 按 0 处理', () {
      expect(formatSpeed(-1), '0 B/s');
      expect(formatSpeed(double.nan), '0 B/s');
    });
  });

  group('formatCount', () {
    test('千位以内原样显示', () {
      expect(formatCount(0), '0');
      expect(formatCount(999), '999');
    });

    test('千位以上缩写并去掉多余的 .0', () {
      expect(formatCount(1000), '1k');
      expect(formatCount(12345), '12.3k');
      expect(formatCount(1500000), '1.5M');
      expect(formatCount(2500000000), '2.5B');
    });
  });

  group('formatRelativeTime', () {
    final now = DateTime(2026, 12, 31, 12, 0, 0);

    test('null 返回空字符串', () {
      expect(formatRelativeTime(null, now: now), '');
    });

    test('刚刚 / 分钟 / 小时 / 天', () {
      expect(formatRelativeTime(now, now: now), '刚刚');
      expect(formatRelativeTime(now.subtract(const Duration(seconds: 59)), now: now), '刚刚');
      expect(formatRelativeTime(now.subtract(const Duration(minutes: 3)), now: now), '3 分钟前');
      expect(formatRelativeTime(now.subtract(const Duration(minutes: 59)), now: now), '59 分钟前');
      expect(formatRelativeTime(now.subtract(const Duration(hours: 2)), now: now), '2 小时前');
      expect(formatRelativeTime(now.subtract(const Duration(hours: 23)), now: now), '23 小时前');
      expect(formatRelativeTime(now.subtract(const Duration(days: 3)), now: now), '3 天前');
      expect(formatRelativeTime(now.subtract(const Duration(days: 30)), now: now), '30 天前');
    });

    test('超过 30 天显示 yyyy-MM-dd', () {
      expect(
        formatRelativeTime(now.subtract(const Duration(days: 31)), now: now),
        '2026-11-30',
      );
      expect(formatRelativeTime(DateTime(2024, 1, 1), now: now), '2024-01-01');
      expect(formatDate(DateTime(2024, 2, 3)), '2024-02-03');
    });

    test('未来时间（时钟偏差）按刚刚处理', () {
      expect(
        formatRelativeTime(now.add(const Duration(minutes: 5)), now: now),
        '刚刚',
      );
    });

    test('不传 now 时使用当前时间', () {
      expect(formatRelativeTime(DateTime.now()), '刚刚');
    });
  });

  group('formatDuration', () {
    test('按单位从高到低输出并省略为零的高位单位', () {
      expect(formatDuration(const Duration()), '0s');
      expect(formatDuration(const Duration(seconds: 5)), '5s');
      expect(formatDuration(const Duration(seconds: 80)), '1m20s');
      expect(formatDuration(const Duration(minutes: 2)), '2m');
      expect(formatDuration(const Duration(hours: 1, minutes: 2, seconds: 3)), '1h2m3s');
      expect(formatDuration(const Duration(hours: 1)), '1h');
      expect(formatDuration(const Duration(milliseconds: 900)), '0s');
    });

    test('负数按 0 秒处理', () {
      expect(formatDuration(const Duration(seconds: -5)), '0s');
    });
  });
}
