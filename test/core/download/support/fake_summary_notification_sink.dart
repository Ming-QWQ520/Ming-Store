import 'package:ming_store/core/download/summary_notification.dart';

/// 记录调用的伪汇总通知出口：不触碰任何插件。
class FakeSummaryNotificationSink implements SummaryNotificationSink {
  final List<SummaryNotificationContent> shown = [];
  int cancelCalls = 0;

  /// 最近一次显示的内容；尚未显示过时为 null。
  SummaryNotificationContent? get last => shown.isEmpty ? null : shown.last;

  @override
  Future<void> show(SummaryNotificationContent content) async {
    shown.add(content);
  }

  @override
  Future<void> cancel() async {
    cancelCalls++;
  }
}
