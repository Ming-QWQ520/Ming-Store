import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ming_store/core/download/download_models.dart';

DownloadTaskInfo task({
  required String id,
  DownloadStatus status = DownloadStatus.running,
  double progress = 0,
  String? expectedSha256,
  bool sha256Verified = false,
}) {
  return DownloadTaskInfo(
    id: id,
    owner: 'o',
    repo: 'r',
    url: 'https://github.com/o/r/releases/download/v1/$id.apk',
    fileName: '$id.apk',
    releaseTag: 'v1',
    isApk: true,
    status: status,
    progress: progress,
    downloadedBytes: (progress * 100).round(),
    totalBytes: 100,
    speedBytesPerSecond: 0,
    createdAt: DateTime(2026, 1, 1),
    expectedSha256: expectedSha256,
    sha256Verified: sha256Verified,
  );
}

void main() {
  group('DownloadTaskInfo', () {
    test('percent 把进度换算为 0–100 的整数', () {
      expect(task(id: 'a', progress: 0).percent, 0);
      expect(task(id: 'a', progress: 0.125).percent, 13);
      expect(task(id: 'a', progress: 0.999).percent, 100);
      expect(task(id: 'a', progress: 1).percent, 100);
    });

    test('isActive / isFinished 覆盖全部状态', () {
      for (final status in DownloadStatus.values) {
        final t = task(id: status.name, status: status);
        final active =
            status == DownloadStatus.queued ||
            status == DownloadStatus.running ||
            status == DownloadStatus.verifying;
        final finished =
            status == DownloadStatus.completed ||
            status == DownloadStatus.failed ||
            status == DownloadStatus.cancelled;
        expect(t.isActive, active, reason: status.name);
        expect(t.isFinished, finished, reason: status.name);
        expect(t.isActive && t.isFinished, isFalse, reason: status.name);
      }
    });

    test('needsVerification / isVerified', () {
      expect(task(id: 'a').needsVerification, isFalse);
      expect(task(id: 'a').isVerified, isTrue, reason: '无需校验视为通过');
      expect(task(id: 'a', expectedSha256: '').needsVerification, isFalse);
      final withHash = task(id: 'a', expectedSha256: 'abc');
      expect(withHash.needsVerification, isTrue);
      expect(withHash.isVerified, isFalse);
      expect(
        task(id: 'a', expectedSha256: 'abc', sha256Verified: true).isVerified,
        isTrue,
      );
    });

    test('toJson / fromJson 往返保留全部字段', () {
      final original = task(
        id: 'roundtrip',
        status: DownloadStatus.failed,
        progress: 0.42,
        expectedSha256: 'deadbeef',
        sha256Verified: true,
      ).copyWith(
        error: 'boom',
        localPath: '/tmp/x.apk',
        sha256: 'cafebabe',
        installPrompted: true,
      );
      final restored = DownloadTaskInfo.fromJson(
        jsonDecode(jsonEncode(original.toJson())) as Map<String, Object?>,
      );
      expect(restored.toJson(), original.toJson());
      expect(restored.createdAt, original.createdAt);
      expect(restored.error, 'boom');
      expect(restored.installPrompted, isTrue);
    });

    test('fromJson 对缺失或非法字段使用安全默认值', () {
      final restored = DownloadTaskInfo.fromJson(const {'id': 'x', 'status': 'nope'});
      expect(restored.id, 'x');
      expect(restored.status, DownloadStatus.queued);
      expect(restored.progress, 0);
      expect(restored.createdAt, DateTime.fromMillisecondsSinceEpoch(0));
      expect(restored.isApk, isFalse);
    });

    test('copyWith 的 clearError 只清除错误', () {
      final failed = task(id: 'a', status: DownloadStatus.failed).copyWith(error: 'x');
      final cleared = failed.copyWith(clearError: true, status: DownloadStatus.queued);
      expect(cleared.error, isNull);
      expect(cleared.status, DownloadStatus.queued);
      expect(failed.error, 'x');
    });

    test('encodeList / decodeList 往返，损坏输入返回空列表', () {
      final tasks = [
        task(id: 'a'),
        task(id: 'b', status: DownloadStatus.completed, progress: 1),
      ];
      final decoded = DownloadTaskInfo.decodeList(DownloadTaskInfo.encodeList(tasks));
      expect(decoded.map((t) => t.id), ['a', 'b']);
      expect(decoded[1].status, DownloadStatus.completed);
      expect(DownloadTaskInfo.decodeList(null), isEmpty);
      expect(DownloadTaskInfo.decodeList(''), isEmpty);
      expect(DownloadTaskInfo.decodeList('not json'), isEmpty);
      expect(DownloadTaskInfo.decodeList('{"a":1}'), isEmpty);
      expect(DownloadTaskInfo.decodeList('[1, "x"]'), isEmpty);
    });
  });

  group('DownloadManagerState', () {
    test('overallProgress：已完成记 1，其余按进度取平均值', () {
      final state = DownloadManagerState(tasks: [
        task(id: 'done', status: DownloadStatus.completed, progress: 1),
        task(id: 'half', progress: 0.5),
        task(id: 'quarter', status: DownloadStatus.paused, progress: 0.25),
      ]);
      expect(state.overallProgress, closeTo((1 + 0.5 + 0.25) / 3, 1e-9));
      expect(DownloadManagerState.empty.overallProgress, 0);
      expect(const DownloadManagerState(tasks: []).totalCount, 0);
    });

    test('overallProgress 忽略越界进度', () {
      final state = DownloadManagerState(tasks: [task(id: 'a', progress: 2)]);
      expect(state.overallProgress, 1);
    });

    test('activeTasks / completedTasks / hasActiveTasks', () {
      final state = DownloadManagerState(tasks: [
        task(id: 'q', status: DownloadStatus.queued),
        task(id: 'r', status: DownloadStatus.running),
        task(id: 'v', status: DownloadStatus.verifying),
        task(id: 'p', status: DownloadStatus.paused),
        task(id: 'c', status: DownloadStatus.completed),
        task(id: 'f', status: DownloadStatus.failed),
      ]);
      expect(state.activeTasks.map((t) => t.id), ['q', 'r', 'v']);
      expect(state.completedTasks.map((t) => t.id), ['c']);
      expect(state.hasActiveTasks, isTrue);
      expect(state.taskById('p')?.status, DownloadStatus.paused);
      expect(state.taskById('missing'), isNull);
      expect(state.totalCount, 6);
      expect(state.completedCount, 1);
    });

    test('totalSpeed 只累计活动任务的速度', () {
      final base = DownloadManagerState(tasks: [
        task(id: 'r', status: DownloadStatus.running).copyWith(speedBytesPerSecond: 100),
        task(id: 'q', status: DownloadStatus.queued).copyWith(speedBytesPerSecond: 50),
        task(id: 'p', status: DownloadStatus.paused).copyWith(speedBytesPerSecond: 999),
        task(id: 'c', status: DownloadStatus.completed).copyWith(speedBytesPerSecond: 999),
      ]);
      expect(base.totalSpeed, 150);
    });

    test('copyWith 保留未传入的字段', () {
      const state = DownloadManagerState(tasks: [], serviceRunning: true);
      expect(state.copyWith().serviceRunning, isTrue);
      expect(state.copyWith(serviceRunning: false).serviceRunning, isFalse);
    });
  });
}
