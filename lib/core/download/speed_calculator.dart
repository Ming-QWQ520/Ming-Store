/// 下载速度计算器。
///
/// 下载器只提供“某时刻已下载字节数”，速度需要由相邻两次采样自行推算。
/// 单次采样算出的瞬时速度抖动很大（网络波动、数据包到达不均匀），
/// 因此用指数滑动平均（EMA）做平滑：新样本权重 [alpha]，历史权重 1 - alpha。
class SpeedCalculator {
  SpeedCalculator({this.alpha = defaultAlpha, this.minimumInterval = Duration.zero})
    : assert(alpha > 0 && alpha <= 1, 'alpha 必须在 (0, 1] 之间');

  /// 新样本的默认权重：约等于最近 3 个样本的平均，兼顾平滑与响应速度。
  static const double defaultAlpha = 0.3;

  /// 平滑系数，越大越灵敏、越小越平滑。
  final double alpha;

  /// 两次采样之间的最小间隔；间隔过短的采样只累计字节、不参与计算，
  /// 避免时间精度不足导致的除零或速度尖峰。
  final Duration minimumInterval;

  int? _lastBytes;
  DateTime? _lastTime;
  double? _smoothed;

  /// 当前平滑后的速度（字节/秒）；尚无有效样本时为 null。
  double? get speedBytesPerSecond => _smoothed;

  /// 是否已建立首个基线样本。
  bool get hasBaseline => _lastBytes != null;

  /// 加入一次采样（[time] 时刻已下载 [bytes] 字节），返回平滑后的速度。
  ///
  /// 首个采样只建立基线，返回 null；字节数回退（任务重新开始）时重置基线并返回 null。
  double? add({required DateTime time, required int bytes}) {
    final lastBytes = _lastBytes;
    final lastTime = _lastTime;
    if (lastBytes == null || lastTime == null) {
      _lastBytes = bytes;
      _lastTime = time;
      return null;
    }
    final delta = bytes - lastBytes;
    if (delta < 0) {
      // 计数回退说明下载已重新开始，旧基线无意义
      reset();
      _lastBytes = bytes;
      _lastTime = time;
      return null;
    }
    final elapsed = time.difference(lastTime);
    if (elapsed <= Duration.zero || elapsed < minimumInterval) {
      // 保留旧基线，让下一次有效采样覆盖更长的时间跨度
      return _smoothed;
    }
    final seconds = elapsed.inMicroseconds / Duration.microsecondsPerSecond;
    final instantaneous = delta / seconds;
    final smoothed = _smoothed;
    final next =
        smoothed == null
            ? instantaneous
            : alpha * instantaneous + (1 - alpha) * smoothed;
    _smoothed = next;
    _lastBytes = bytes;
    _lastTime = time;
    return next;
  }

  /// 清空全部样本，下一次 [add] 重新建立基线。
  void reset() {
    _lastBytes = null;
    _lastTime = null;
    _smoothed = null;
  }
}
