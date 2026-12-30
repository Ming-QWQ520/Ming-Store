import 'dart:async';

import 'package:background_downloader/background_downloader.dart' show FileDownloader;
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'package:ming_store/core/download/background_downloader_backend.dart'
    show BackgroundDownloaderBackend;
import 'package:ming_store/core/download/download_models.dart';
import 'package:ming_store/core/download/l10n/download_strings.dart';

part 'summary_notification_background.dart';

/// 汇总通知的动作 id（`AndroidNotificationAction.id`）；点击通知主体时 payload 为 [open]。
abstract final class SummaryNotificationAction {
  /// 暂停全部进行中的任务。
  static const String pauseAll = 'pause_all';

  /// 继续全部已暂停的任务。
  static const String resumeAll = 'resume_all';

  /// 点击通知主体，跳转下载管理页。
  static const String open = 'open';
}

/// 汇总通知要展示的纯数据，由 [contentOf] 从下载状态推导。
class SummaryNotificationContent {
  const SummaryNotificationContent({
    required this.finished,
    required this.total,
    required this.progressPercent,
    required this.runningCount,
    required this.pausedCount,
    required this.title,
    required this.body,
  });

  /// 已完成的任务数。
  final int finished;

  /// 全部任务数（含已暂停、失败与已取消）。
  final int total;

  /// 总进度百分比（0–100）。
  final int progressPercent;

  /// 进行中的任务数（排队中、下载中、校验中）。
  final int runningCount;

  /// 已暂停的任务数。
  final int pausedCount;

  final String title;
  final String body;

  /// 文案与动作集合是否一致；一致时两条通知只有进度条不同。
  ///
  /// 动作按钮与 ongoing 标记只取决于“是否有进行中 / 已暂停任务”，
  /// 这些变化需要立即送达，而单纯进度变化可以节流。
  bool hasSameLayoutAs(SummaryNotificationContent? other) =>
      other != null &&
      other.title == title &&
      other.body == body &&
      (other.runningCount > 0) == (runningCount > 0) &&
      (other.pausedCount > 0) == (pausedCount > 0);

  @override
  bool operator ==(Object other) =>
      other is SummaryNotificationContent &&
      other.finished == finished &&
      other.total == total &&
      other.progressPercent == progressPercent &&
      other.runningCount == runningCount &&
      other.pausedCount == pausedCount &&
      other.title == title &&
      other.body == body;

  @override
  int get hashCode => Object.hash(
    finished,
    total,
    progressPercent,
    runningCount,
    pausedCount,
    title,
    body,
  );

  @override
  String toString() =>
      'SummaryNotificationContent($finished/$total, $progressPercent%, '
      '进行中 $runningCount, 已暂停 $pausedCount)';
}

/// 由下载状态推导汇总通知内容。
///
/// 没有任务，或全部任务都已结束（完成 / 失败 / 取消）时返回 null，表示应撤销通知；
/// 只要有进行中或已暂停的任务就返回内容，正文如“已完成 2 / 总计 5，已暂停 1”。
SummaryNotificationContent? contentOf(DownloadManagerState state) {
  if (state.tasks.isEmpty) return null;
  var running = 0;
  var paused = 0;
  for (final task in state.tasks) {
    if (task.isActive) {
      running++;
    } else if (task.status == DownloadStatus.paused) {
      paused++;
    }
  }
  if (running == 0 && paused == 0) return null;
  final finished = state.completedCount;
  final total = state.totalCount;
  return SummaryNotificationContent(
    finished: finished,
    total: total,
    progressPercent: (state.overallProgress.clamp(0.0, 1.0) * 100).round(),
    runningCount: running,
    pausedCount: paused,
    title: DownloadStrings.summaryTitleOf(running: running),
    body: DownloadStrings.summaryBodyOf(
      finished: finished,
      total: total,
      paused: paused,
    ),
  );
}

/// 汇总通知出口：把“已完成 X / 总计 Y”与暂停 / 继续动作同步到通知栏。
///
/// 实现须自行处理平台调用失败，不向调用方抛出异常。
abstract interface class SummaryNotificationSink {
  /// 显示或更新汇总通知。
  Future<void> show(SummaryNotificationContent content);

  /// 撤销汇总通知；通知当前未显示时为空操作。
  Future<void> cancel();
}

/// 实际发送汇总通知的函数（生产环境调用插件，测试中替换为记录函数）。
typedef SummaryNotificationSender =
    Future<void> Function(SummaryNotificationContent content);

/// 基于 flutter_local_notifications 的汇总通知实现。
///
/// 通知 id 固定为 [notificationId]，因此反复 [show] 只会更新同一条通知。
/// 发送经过去重与节流：内容未变化不重复发送；仅进度变化时两次发送的间隔
/// 不小于 [defaultMinInterval]；文案或动作集合变化时立即发送。
class LocalSummaryNotificationSink implements SummaryNotificationSink {
  LocalSummaryNotificationSink({
    Duration minInterval = defaultMinInterval,
  }) : _send = _sendViaPlugin,
       _cancelNotification = _cancelViaPlugin,
       _minInterval = minInterval;

  /// 仅供测试：用自定义的发送 / 撤销函数替换插件调用，以验证去重与节流。
  LocalSummaryNotificationSink.forTesting({
    required SummaryNotificationSender send,
    required Future<void> Function() cancelNotification,
    Duration minInterval = defaultMinInterval,
  }) : _send = send,
       _cancelNotification = cancelNotification,
       _minInterval = minInterval;

  /// 汇总通知使用的固定 id。
  ///
  /// background_downloader 的每任务通知以任务 id 的哈希值为通知 id，
  /// 与这里的固定值互不覆盖。
  static const int notificationId = 1001;

  /// 通知通道 id。
  static const String channelId = 'download_summary';

  /// 仅进度变化时两次发送的最小间隔。
  static const Duration defaultMinInterval = Duration(seconds: 1);

  /// 状态栏小图标（`res/drawable/ic_stat_download.xml`）。
  static const String _icon = 'ic_stat_download';

  final SummaryNotificationSender _send;
  final Future<void> Function() _cancelNotification;
  final Duration _minInterval;

  /// 最新待发送的内容。
  SummaryNotificationContent? _queued;

  /// 最近一次已发送的内容；通知被撤销后为 null。
  SummaryNotificationContent? _shown;
  DateTime? _shownAt;
  Timer? _timer;
  bool _sending = false;
  bool _cancelWhenIdle = false;
  bool _initialized = false;
  bool _disposed = false;

  /// 插件初始化完成后的 Future；发送前等待它，保证默认图标与动作回调已就绪。
  Future<void> _ready = Future<void>.value();

  /// 初始化插件并注册点击回调。
  ///
  /// - 主 isolate：[onAction] 收到 [SummaryNotificationAction.open]（App 运行中点击通知主体）
  ///   以及动作按钮（若将来改为 `showsUserInterface: true`）；
  /// - 后台 isolate：由 [summaryNotificationActionBackground] 处理“暂停全部 / 继续全部”；
  /// - 冷启动：点击通知拉起 App 时上述回调都不会触发，这里从启动详情中补发一次。
  Future<void> initialize({
    required void Function(String action) onAction,
  }) async {
    if (_initialized) return;
    _initialized = true;
    final ready = _doInitialize(onAction);
    _ready = ready;
    await ready;
  }

  Future<void> _doInitialize(void Function(String action) onAction) async {
    try {
      const settings = InitializationSettings(
        android: AndroidInitializationSettings(_icon),
      );
      await FlutterLocalNotificationsPlugin().initialize(
        settings: settings,
        onDidReceiveNotificationResponse: (response) =>
            onAction(_actionOf(response)),
        onDidReceiveBackgroundNotificationResponse:
            summaryNotificationActionBackground,
      );
      final launch = await FlutterLocalNotificationsPlugin()
          .getNotificationAppLaunchDetails();
      final response = launch?.notificationResponse;
      if ((launch?.didNotificationLaunchApp ?? false) &&
          response != null &&
          response.id == notificationId) {
        onAction(_actionOf(response));
      }
    } on Exception catch (error) {
      // 初始化失败（例如缺少图标资源）只影响通知栏展示，不应中断下载流程
      debugPrint('初始化下载汇总通知失败：$error');
    }
  }

  @override
  Future<void> show(SummaryNotificationContent content) async {
    if (_disposed || content == _queued) return;
    _queued = content;
    if (_timer != null && !content.hasSameLayoutAs(_shown)) {
      // 文案或动作变化不必等待进度节流窗口
      _timer!.cancel();
      _timer = null;
    }
    if (_timer == null) await _drain();
  }

  @override
  Future<void> cancel() async {
    if (_disposed) return;
    _timer?.cancel();
    _timer = null;
    _queued = null;
    final visible = _shown != null || _sending;
    _shown = null;
    _shownAt = null;
    if (!visible) return;
    if (_sending) {
      // 发送中的那条通知会在发送完成后被撤销
      _cancelWhenIdle = true;
      return;
    }
    await _cancelNotification();
  }

  /// 释放定时器；之后对 [show] / [cancel] 的调用不再产生任何平台调用。
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _timer = null;
    _queued = null;
  }

  /// 依次发送排队的内容，直到没有新内容或需要等待节流窗口。
  Future<void> _drain() async {
    _timer = null;
    if (_sending) return;
    _sending = true;
    try {
      while (!_cancelWhenIdle) {
        final queued = _queued;
        if (queued == null || queued == _shown) break;
        final wait = _waitBefore(queued);
        if (wait > Duration.zero) {
          _timer = Timer(wait, _drain);
          break;
        }
        await _ready;
        // 等待初始化期间可能已收到 cancel 或更新的内容
        if (_cancelWhenIdle || !identical(_queued, queued)) continue;
        await _send(queued);
        // 发送期间收到 cancel：通知马上会被撤销，不记录为已显示
        if (_cancelWhenIdle) break;
        _shown = queued;
        _shownAt = DateTime.now();
      }
    } finally {
      _sending = false;
      if (_cancelWhenIdle) {
        _cancelWhenIdle = false;
        await _cancelNotification();
      }
      // 发送或撤销期间又有新内容到达时继续处理
      if (_queued != null && _queued != _shown && _timer == null) {
        await _drain();
      }
    }
  }

  /// 仅进度变化时返回距离上次发送满 [_minInterval] 还需等待的时间。
  Duration _waitBefore(SummaryNotificationContent content) {
    final shownAt = _shownAt;
    if (shownAt == null || !content.hasSameLayoutAs(_shown)) {
      return Duration.zero;
    }
    final remaining = _minInterval - DateTime.now().difference(shownAt);
    return remaining.isNegative ? Duration.zero : remaining;
  }

  static String _actionOf(NotificationResponse response) =>
      response.actionId ?? SummaryNotificationAction.open;

  static Future<void> _sendViaPlugin(SummaryNotificationContent content) async {
    final actions = <AndroidNotificationAction>[
      if (content.runningCount > 0)
        const AndroidNotificationAction(
          SummaryNotificationAction.pauseAll,
          DownloadStrings.summaryPauseAll,
          showsUserInterface: false,
          cancelNotification: false,
        ),
      // “继续全部”会拉起 App 并由主 isolate 处理：background_downloader 会把
      // 后台引擎发起 resume 的任务回调改送到后台引擎，主 isolate 将收不到进度与完成事件。
      if (content.pausedCount > 0)
        const AndroidNotificationAction(
          SummaryNotificationAction.resumeAll,
          DownloadStrings.summaryResumeAll,
          showsUserInterface: true,
          cancelNotification: false,
        ),
    ];
    final details = AndroidNotificationDetails(
      channelId,
      DownloadStrings.summaryChannelName,
      channelDescription: DownloadStrings.summaryChannelDescription,
      importance: Importance.low,
      onlyAlertOnce: true,
      showWhen: false,
      channelShowBadge: false,
      showProgress: true,
      maxProgress: 100,
      progress: content.progressPercent,
      ongoing: content.runningCount > 0,
      autoCancel: false,
      actions: actions,
    );
    try {
      await FlutterLocalNotificationsPlugin().show(
        id: notificationId,
        title: content.title,
        body: content.body,
        notificationDetails: NotificationDetails(android: details),
        payload: SummaryNotificationAction.open,
      );
    } on Exception catch (error) {
      // 通知栏展示失败不影响下载本身
      debugPrint('更新下载汇总通知失败：$error');
    }
  }

  static Future<void> _cancelViaPlugin() async {
    try {
      await FlutterLocalNotificationsPlugin().cancel(id: notificationId);
    } on Exception catch (error) {
      debugPrint('撤销下载汇总通知失败：$error');
    }
  }
}
