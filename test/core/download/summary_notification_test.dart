import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ming_store/core/download/download_backend.dart';
import 'package:ming_store/core/download/download_manager.dart';
import 'package:ming_store/core/download/download_models.dart';
import 'package:ming_store/core/download/download_open_request.dart';
import 'package:ming_store/core/download/l10n/download_strings.dart';
import 'package:ming_store/core/download/summary_notification.dart';

import './support/download_test_env.dart';
import './support/fake_summary_notification_sink.dart';

const _content = 'hello ming-store';
const _url = 'https://github.com/o/r/releases/download/v1.0.0/app.apk';

/// 把 Provider 自身的 Ref 交给测试，以便以与生产环境相同的方式调用动作分发函数。
final _refProbe = Provider<Ref>((ref) => ref);

/// 等待事件循环与短定时器（节流测试使用 60ms 间隔）跑完。
Future<void> _pump() => Future<void>.delayed(const Duration(milliseconds: 150));

DownloadTaskInfo _task(
  String id,
  DownloadStatus status, {
  double progress = 0,
}) => DownloadTaskInfo(
  id: id,
  owner: 'o',
  repo: 'r',
  url: '$_url?$id',
  fileName: '$id.apk',
  releaseTag: 'v1',
  isApk: true,
  status: status,
  progress: progress,
  downloadedBytes: (progress * 100).round(),
  totalBytes: 100,
  speedBytesPerSecond: 0,
  createdAt: DateTime(2026, 1, 1),
);

DownloadManagerState _state(List<DownloadTaskInfo> tasks) =>
    DownloadManagerState(tasks: tasks);

/// 一个进行中任务的汇总内容；[paused] 改变动作集合（出现“继续全部”）。
SummaryNotificationContent _summary({int percent = 10, int paused = 0}) =>
    SummaryNotificationContent(
      finished: 0,
      total: 2,
      progressPercent: percent,
      runningCount: 1,
      pausedCount: paused,
      title: '正在下载 1 个文件',
      body: paused > 0 ? '已完成 0 / 总计 2，已暂停 1' : '已完成 0 / 总计 2',
    );

/// 收集“打开下载管理页”请求的监听器。
List<DownloadOpenRequest> _collectOpenRequests(ProviderContainer container) {
  final requests = <DownloadOpenRequest>[];
  final subscription = container.listen(downloadOpenRequestProvider, (_, next) {
    if (next.hasValue) requests.add(next.requireValue);
  });
  addTearDown(subscription.close);
  return requests;
}

void main() {
  late ProviderContainer container;
  late DownloadManager manager;

  setUp(() async {
    await DownloadTestEnv.setUp();
    container = ProviderContainer(overrides: DownloadTestEnv.overrides());
    manager = container.read(downloadManagerProvider.notifier);
    // 构造时就会开始从数据库恢复；等恢复完成后再操作，落库行为才是确定的
    await manager.ready;
  });

  tearDown(() async {
    container.dispose();
    await DownloadTestEnv.tearDown();
  });

  /// 等待节流定时器与异步收尾完成。
  Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 700));

  DownloadTaskInfo taskOf(String id) => container.read(downloadManagerProvider).taskById(id)!;

  group('contentOf', () {
    test('没有任务时返回 null', () {
      expect(contentOf(DownloadManagerState.empty), isNull);
    });

    test('单个下载中的任务：进度取总进度，正文为“已完成 0 / 总计 1”', () {
      final content = contentOf(_state([_task('a', DownloadStatus.running, progress: 0.5)]))!;
      expect(content.finished, 0);
      expect(content.total, 1);
      expect(content.progressPercent, 50);
      expect(content.runningCount, 1);
      expect(content.pausedCount, 0);
      expect(content.title, '正在下载 1 个文件');
      expect(content.body, '已完成 0 / 总计 1');
    });

    test('包含已暂停任务时正文追加“，已暂停 N”', () {
      final content = contentOf(
        _state([
          _task('c1', DownloadStatus.completed, progress: 1),
          _task('c2', DownloadStatus.completed, progress: 1),
          _task('r', DownloadStatus.running, progress: 0.5),
          _task('p', DownloadStatus.paused, progress: 0.2),
          _task('f', DownloadStatus.failed),
        ]),
      )!;
      expect(content.finished, 2);
      expect(content.total, 5);
      // (1 + 1 + 0.5 + 0.2 + 0) / 5 = 0.54
      expect(content.progressPercent, 54);
      expect(content.runningCount, 1);
      expect(content.pausedCount, 1);
      expect(content.title, '正在下载 1 个文件');
      expect(content.body, '已完成 2 / 总计 5，已暂停 1');
    });

    test('只有已暂停任务时标题为“下载已暂停”，且不计入进行中', () {
      final content = contentOf(
        _state([
          _task('p', DownloadStatus.paused),
          _task('c', DownloadStatus.completed, progress: 1),
        ]),
      )!;
      expect(content.runningCount, 0);
      expect(content.pausedCount, 1);
      expect(content.title, DownloadStrings.summaryPausedTitle);
      expect(content.progressPercent, 50);
      expect(content.body, '已完成 1 / 总计 2，已暂停 1');
    });

    test('排队中与校验中的任务计入进行中', () {
      final content = contentOf(
        _state([
          _task('q', DownloadStatus.queued),
          _task('v', DownloadStatus.verifying, progress: 1),
        ]),
      )!;
      expect(content.runningCount, 2);
      expect(content.pausedCount, 0);
    });

    test('全部任务已结束（完成 / 失败 / 取消）时返回 null', () {
      final state = _state([
        _task('c', DownloadStatus.completed, progress: 1),
        _task('f', DownloadStatus.failed),
        _task('x', DownloadStatus.cancelled),
      ]);
      expect(contentOf(state), isNull);
    });

    test('相等性包含进度；布局比较只看文案与动作集合', () {
      final running = _summary(percent: 10);
      final progressed = _summary(percent: 20);
      final withPaused = _summary(percent: 10, paused: 1);
      expect(running, isNot(progressed));
      expect(running.hasSameLayoutAs(progressed), isTrue);
      expect(running.hasSameLayoutAs(withPaused), isFalse);
      expect(running.hasSameLayoutAs(null), isFalse);
    });
  });

  group('DownloadManager 同步汇总通知', () {
    // Dart 不支持函数体内的局部 getter，用局部函数代替。
    FakeSummaryNotificationSink sink() => DownloadTestEnv.summarySink;

    test('启动时没有任务：不显示通知，只撤销可能残留的旧通知', () {
      expect(sink().shown, isEmpty);
      expect(sink().cancelCalls, 1);
    });

    test('入队 → 进度 → 完成：先显示汇总，进度变化后更新，全部完成后撤销', () async {
      // 启动恢复时没有任务，会先撤销一次可能残留的旧通知
      final before = sink().cancelCalls;
      final id = await manager.enqueue(
        owner: 'o',
        repo: 'r',
        url: _url,
        fileName: 'app.apk',
      );
      expect(sink().last!.total, 1);
      expect(sink().last!.runningCount, 1);
      expect(sink().last!.progressPercent, 0);

      final path = await DownloadTestEnv.createFile('o_r_app.apk', _content.codeUnits);
      expect(taskOf(id).localPath, path);

      final backend = DownloadTestEnv.backend;
      backend.emitStatus(id, DownloadBackendStatus.running);
      backend.emitProgress(id, 0.5, expectedFileSize: 100);
      await settle();
      expect(sink().last!.progressPercent, 50);
      expect(sink().last!.finished, 0);

      backend.emitStatus(id, DownloadBackendStatus.complete);
      await settle();
      expect(taskOf(id).status, DownloadStatus.completed);
      expect(sink().cancelCalls, before + 1, reason: '没有需要展示的任务后撤销通知');
    });

    test('暂停全部后通知反映已暂停数量，且不再有进行中任务', () async {
      await manager.enqueue(owner: 'o', repo: 'r', url: '$_url?a', fileName: 'a.apk');
      await manager.enqueue(owner: 'o', repo: 'r', url: '$_url?b', fileName: 'b.apk');
      await manager.pauseAll();
      expect(sink().last!.runningCount, 0);
      expect(sink().last!.pausedCount, 2);
      expect(sink().last!.title, DownloadStrings.summaryPausedTitle);
      expect(sink().last!.body, '已完成 0 / 总计 2，已暂停 2');
      expect(sink().cancelCalls, 1, reason: '撤销只发生在启动恢复那一刻');
    });

    test('全部取消后撤销通知', () async {
      final id = await manager.enqueue(owner: 'o', repo: 'r', url: _url, fileName: 'a.apk');
      final before = sink().cancelCalls;
      await manager.cancel(id);
      expect(sink().cancelCalls, before + 1);
    });
  });

  group('通知动作分发', () {
    test('pause_all / resume_all 调用下载管理器的对应方法', () async {
      final id = await manager.enqueue(owner: 'o', repo: 'r', url: _url, fileName: 'a.apk');
      final ref = container.read(_refProbe);

      handleSummaryNotificationAction(ref, SummaryNotificationAction.pauseAll);
      await Future<void>.delayed(Duration.zero);
      expect(taskOf(id).status, DownloadStatus.paused);
      expect(DownloadTestEnv.backend.pauseAllCalls, 1);

      handleSummaryNotificationAction(ref, SummaryNotificationAction.resumeAll);
      await Future<void>.delayed(Duration.zero);
      expect(taskOf(id).status, DownloadStatus.queued);
      expect(DownloadTestEnv.backend.resumed, [id]);
    });

    test('open 动作发出打开下载管理页的请求', () async {
      final requests = _collectOpenRequests(container);
      await Future<void>.delayed(Duration.zero);

      handleSummaryNotificationAction(
        container.read(_refProbe),
        SummaryNotificationAction.open,
      );
      await _pump();
      expect(requests, [const DownloadOpenRequest()]);
    });

    test('未知动作不影响下载状态', () async {
      final id = await manager.enqueue(owner: 'o', repo: 'r', url: _url, fileName: 'a.apk');
      handleSummaryNotificationAction(container.read(_refProbe), 'unknown_action');
      await Future<void>.delayed(Duration.zero);
      expect(taskOf(id).status, DownloadStatus.queued);
    });
  });

  group('打开下载管理页请求', () {
    test('订阅前的请求会被缓冲，首个订阅者出现后一次性送达', () async {
      final relay = container.read(downloadOpenRequestRelayProvider);
      relay.request(const DownloadOpenRequest());

      final requests = _collectOpenRequests(container);
      await _pump();
      expect(requests, hasLength(1));

      relay.request(const DownloadOpenRequest(taskId: 't'));
      await _pump();
      expect(requests.map((request) => request.taskId), [null, 't']);
    });

    test('每任务通知的点击同样转成打开请求', () async {
      final requests = _collectOpenRequests(container);
      await Future<void>.delayed(Duration.zero);

      DownloadTestEnv.backend.emit(
        const DownloadNotificationTapEvent(taskId: 'task-1'),
      );
      await _pump();
      expect(requests.single.taskId, 'task-1');
    });
  });

  group('LocalSummaryNotificationSink 去重与节流', () {
    late List<SummaryNotificationContent> sent;
    late int cancelCalls;

    SummaryNotificationContent content(
      int percent, {
      int paused = 0,
      int running = 1,
    }) => SummaryNotificationContent(
      finished: 0,
      total: 3,
      progressPercent: percent,
      runningCount: running,
      pausedCount: paused,
      title: DownloadStrings.summaryTitleOf(running: running),
      body: DownloadStrings.summaryBodyOf(finished: 0, total: 3, paused: paused),
    );

    /// 构造使用自定义发送函数的 sink；节流间隔缩短为 60ms 以加快测试。
    LocalSummaryNotificationSink createSink({
      Future<void> Function()? beforeSend,
    }) {
      sent = [];
      cancelCalls = 0;
      return LocalSummaryNotificationSink.forTesting(
        send: (item) async {
          await beforeSend?.call();
          sent.add(item);
        },
        cancelNotification: () async {
          cancelCalls++;
        },
        minInterval: const Duration(milliseconds: 60),
      );
    }

    test('相同内容不重复发送', () async {
      final sink = createSink();
      await sink().show(content(10));
      await sink().show(content(10));
      expect(sent, hasLength(1));
    });

    test('仅进度变化时节流发送，且只发送最新进度', () async {
      final sink = createSink();
      await sink().show(content(10));
      await sink().show(content(20));
      expect(sent.map((c) => c.progressPercent), [10], reason: '节流窗口内不发送');
      await sink().show(content(30));
      await _pump();
      expect(sent.map((c) => c.progressPercent), [10, 30]);
    });

    test('文案或动作集合变化时立即发送', () async {
      final sink = createSink();
      await sink().show(content(10));
      await sink().show(content(10, paused: 1));
      expect(sent, hasLength(2), reason: '出现“继续全部”动作，不必等待节流窗口');
    });

    test('通知未显示时 cancel 不调用撤销；有待发送更新时 cancel 会丢弃它', () async {
      final sink = createSink();
      await sink().cancel();
      expect(cancelCalls, 0);

      await sink().show(content(10));
      await sink().show(content(20));
      await sink().cancel();
      expect(cancelCalls, 1);
      await _pump();
      expect(sent, hasLength(1), reason: '排队中的进度不再发送');
    });

    test('发送过程中收到 cancel，发送完成后仍会撤销通知', () async {
      final gate = Completer<void>();
      final sink = createSink(beforeSend: () => gate.future);
      final showing = sink().show(content(10));
      await Future<void>.delayed(Duration.zero);

      await sink().cancel();
      expect(cancelCalls, 0, reason: '发送尚未完成，先登记撤销');

      gate.complete();
      await showing;
      await Future<void>.delayed(Duration.zero);
      expect(sent, hasLength(1));
      expect(cancelCalls, 1);
    });

    test('dispose 之后不再发送', () async {
      final sink = createSink();
      await sink().show(content(10));
      sink().dispose();
      await sink().show(content(50));
      await sink().cancel();
      expect(sent, hasLength(1));
      expect(cancelCalls, 0);
    });
  });
}
