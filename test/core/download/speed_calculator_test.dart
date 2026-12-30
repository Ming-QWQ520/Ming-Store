import 'package:flutter_test/flutter_test.dart';
import 'package:ming_store/core/download/speed_calculator.dart';

void main() {
  group('SpeedCalculator', () {
    test('首个采样只建立基线，不产生速度', () {
      final calculator = SpeedCalculator();
      final start = DateTime(2026, 1, 1);
      expect(calculator.hasBaseline, isFalse);
      expect(
        calculator.add(time: start, bytes: 0),
        isNull,
        reason: '没有时间差无法计算速度',
      );
      expect(calculator.hasBaseline, isTrue);
      expect(calculator.speedBytesPerSecond, isNull);
    });

    test('第二个采样得到瞬时速度', () {
      final calculator = SpeedCalculator();
      final start = DateTime(2026, 1, 1);
      calculator.add(time: start, bytes: 0);
      final speed = calculator.add(time: start.add(const Duration(seconds: 2)), bytes: 3000);
      expect(speed, 1500);
      expect(calculator.speedBytesPerSecond, 1500);
    });

    test('指数滑动平均平滑后续采样', () {
      final calculator = SpeedCalculator(alpha: 0.5);
      final start = DateTime(2026, 1, 1);
      calculator.add(time: start, bytes: 0);
      calculator.add(time: start.add(const Duration(seconds: 1)), bytes: 1000);
      // 瞬时 3000，EMA = 0.5 * 3000 + 0.5 * 1000 = 2000
      final second = calculator.add(
        time: start.add(const Duration(seconds: 2)),
        bytes: 4000,
      );
      expect(second, 2000);
      // 瞬时 0，EMA = 0.5 * 0 + 0.5 * 2000 = 1000
      final third = calculator.add(time: start.add(const Duration(seconds: 3)), bytes: 4000);
      expect(third, 1000);
    });

    test('字节数回退时重置基线', () {
      final calculator = SpeedCalculator();
      final start = DateTime(2026, 1, 1);
      calculator.add(time: start, bytes: 5000);
      calculator.add(time: start.add(const Duration(seconds: 1)), bytes: 6000);
      expect(calculator.speedBytesPerSecond, 1000);
      expect(
        calculator.add(time: start.add(const Duration(seconds: 2)), bytes: 100),
        isNull,
      );
      expect(calculator.speedBytesPerSecond, isNull);
      expect(
        calculator.add(time: start.add(const Duration(seconds: 3)), bytes: 1100),
        1000,
      );
    });

    test('时间间隔为零或倒退时沿用上次速度', () {
      final calculator = SpeedCalculator();
      final start = DateTime(2026, 1, 1);
      calculator.add(time: start, bytes: 0);
      calculator.add(time: start.add(const Duration(seconds: 1)), bytes: 1000);
      expect(calculator.add(time: start.add(const Duration(seconds: 1)), bytes: 2000), 1000);
      expect(calculator.add(time: start, bytes: 3000), 1000);
    });

    test('minimumInterval 之内的采样累计到下一次计算', () {
      final calculator = SpeedCalculator(minimumInterval: const Duration(milliseconds: 500));
      final start = DateTime(2026, 1, 1);
      calculator.add(time: start, bytes: 0);
      // 间隔 100ms：忽略，基线不变
      expect(
        calculator.add(time: start.add(const Duration(milliseconds: 100)), bytes: 500),
        isNull,
      );
      // 间隔 600ms 相对最初基线：1500 / 0.6 = 2500
      expect(
        calculator.add(time: start.add(const Duration(milliseconds: 600)), bytes: 1500),
        closeTo(2500, 1e-9),
      );
    });

    test('reset 后重新建立基线', () {
      final calculator = SpeedCalculator();
      final start = DateTime(2026, 1, 1);
      calculator.add(time: start, bytes: 0);
      calculator.add(time: start.add(const Duration(seconds: 1)), bytes: 1000);
      calculator.reset();
      expect(calculator.hasBaseline, isFalse);
      expect(calculator.speedBytesPerSecond, isNull);
    });

    test('alpha 必须在 (0, 1] 之间', () {
      expect(() => SpeedCalculator(alpha: 0), throwsAssertionError);
      expect(() => SpeedCalculator(alpha: 1.5), throwsAssertionError);
      expect(SpeedCalculator(alpha: 1).alpha, 1);
    });
  });
}
