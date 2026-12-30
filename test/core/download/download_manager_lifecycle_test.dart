import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ming_store/core/download/download_backend.dart';
import 'package:ming_store/core/download/download_manager.dart';
import 'package:ming_store/core/download/download_models.dart';
import 'package:ming_store/core/download/hash_verifier.dart';
import 'package:ming_store/core/download/local_database_provider.dart';

import './support/download_test_env.dart';

const _content = 'hello ming-store';
const _url = 'https://github.com/o/r/releases/download/v1.0.0/app.apk';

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

  group('暂停 / 继续 / 取消', () {
    test('pause → paused，resume → queued，随后 running 事件置为 running', () async {
      final backend = DownloadTestEnv.backend;
      final id = await manager.enqueue(owner: 'o', repo: 'r', url: _url, fileName: 'a.apk');
      await manager.pause(id);
      expect(taskOf(id).status, DownloadStatus.paused);
      expect(backend.paused, [id]);
      expect(container.read(downloadManagerProvider).hasActiveTasks, isFalse);

      await manager.resume(id);
      expect(taskOf(id).status, DownloadStatus.queued);
      expect(backend.resumed, [id]);
      expect(container.read(downloadManagerProvider).hasActiveTasks, isTrue);

      backend.emitStatus(id, DownloadBackendStatus.running);
      expect(taskOf(id).status, DownloadStatus.running);
      backend.emitStatus(id, DownloadBackendStatus.paused);
      expect(taskOf(id).status, DownloadStatus.paused);
      expect(taskOf(id).speedBytesPerSecond, 0);
    });

    test('暂停中的任务忽略进度事件', () async {
      final id = await manager.enqueue(owner: 'o', repo: 'r', url: _url, fileName: 'a.apk');
      await manager.pause(id);
      DownloadTestEnv.backend.emitProgress(id, 0.8, expectedFileSize: 10);
      await settle();
      expect(taskOf(id).status, DownloadStatus.paused);
      expect(taskOf(id).progress, 0);
    });

    test('cancel 置为 cancelled 并通知后端', () async {
      final id = await manager.enqueue(owner: 'o', repo: 'r', url: _url, fileName: 'a.apk');
      await manager.cancel(id);
      expect(taskOf(id).status, DownloadStatus.cancelled);
      expect(DownloadTestEnv.backend.cancelled, [id]);
      await manager.cancel(id);
      expect(DownloadTestEnv.backend.cancelled, [id], reason: '重复取消无副作用');
    });

    test('pauseAll / resumeAll 覆盖全部任务', () async {
      final a = await manager.enqueue(owner: 'o', repo: 'r', url: '$_url?a', fileName: 'a.apk');
      final b = await manager.enqueue(owner: 'o', repo: 'r', url: '$_url?b', fileName: 'b.apk');
      await manager.pauseAll();
      expect(taskOf(a).status, DownloadStatus.paused);
      expect(taskOf(b).status, DownloadStatus.paused);
      expect(DownloadTestEnv.backend.pauseAllCalls, 1);
      await manager.resumeAll();
      expect(taskOf(a).status, DownloadStatus.queued);
      expect(taskOf(b).status, DownloadStatus.queued);
      expect(DownloadTestEnv.backend.resumed, unorderedEquals([a, b]));
    });

    test('失败原因映射为用户可读文案', () async {
      final id = await manager.enqueue(owner: 'o', repo: 'r', url: _url, fileName: 'a.apk');
      DownloadTestEnv.backend.emitStatus(
        id,
        DownloadBackendStatus.failed,
        reason: DownloadFailureReason.http,
      );
      expect(taskOf(id).status, DownloadStatus.failed);
      expect(taskOf(id).error, contains('HTTP'));
      DownloadTestEnv.backend.emitStatus(id, DownloadBackendStatus.notFound);
      expect(taskOf(id).error, contains('404'));
      await manager.retry(id);
      expect(taskOf(id).status, DownloadStatus.queued);
      expect(taskOf(id).error, isNull);
    });
  });

  group('进度节流', () {
    test('总大小未知时速度采用下载器上报的值，不会被本地采样拖向 0', () async {
      final id = await manager.enqueue(owner: 'o', repo: 'r', url: _url, fileName: 'a.apk');
      final backend = DownloadTestEnv.backend;
      // 服务端未声明 Content-Length：进度里没有字节数，无法本地推算速度
      backend.emitProgress(id, 0.1, networkSpeedBytesPerSecond: 2000);
      backend.emitProgress(id, 0.2, networkSpeedBytesPerSecond: 2000);
      backend.emitProgress(id, 0.3, networkSpeedBytesPerSecond: 2000);
      await settle();
      expect(taskOf(id).speedBytesPerSecond, 2000);
      expect(taskOf(id).progress, 0.3);
    });
    test('500ms 内的多次进度只应用最后一次', () async {
      final id = await manager.enqueue(owner: 'o', repo: 'r', url: _url, fileName: 'a.apk');
      final backend = DownloadTestEnv.backend;
      backend.emitProgress(id, 0.1, expectedFileSize: 1000);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(taskOf(id).progress, 0.1, reason: '首个进度立即刷新');
      backend.emitProgress(id, 0.2, expectedFileSize: 1000);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(taskOf(id).progress, 0.1, reason: '节流窗口内不刷新');
      backend.emitProgress(id, 0.3, expectedFileSize: 1000);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(taskOf(id).progress, 0.1, reason: '仍在节流窗口内');
      await Future<void>.delayed(const Duration(milliseconds: 600));
      expect(taskOf(id).progress, 0.3, reason: '窗口结束后应用最新进度');
      expect(taskOf(id).downloadedBytes, 300);
    });

    test('速度由采样计算', () async {
      final id = await manager.enqueue(owner: 'o', repo: 'r', url: _url, fileName: 'a.apk');
      final backend = DownloadTestEnv.backend;
      backend.emitProgress(id, 0.1, expectedFileSize: 1000);
      await Future<void>.delayed(const Duration(milliseconds: 600));
      backend.emitProgress(id, 0.6, expectedFileSize: 1000);
      await Future<void>.delayed(const Duration(milliseconds: 600));
      final speed = taskOf(id).speedBytesPerSecond;
      expect(speed, greaterThan(0));
    });
  });

  group('clearCompleted / markInstallPrompted / removeTasksForFile', () {
    test('clearCompleted 只移除已完成与已取消的记录，不删除文件', () async {
      final done = await manager.enqueue(owner: 'o', repo: 'r', url: '$_url?d', fileName: 'd.apk');
      final path = await DownloadTestEnv.createFile('o_r_d.apk', _content.codeUnits);
      DownloadTestEnv.backend.emitStatus(done, DownloadBackendStatus.complete);
      await settle();
      final cancelled = await manager.enqueue(owner: 'o', repo: 'r', url: '$_url?c', fileName: 'c.apk');
      await manager.cancel(cancelled);
      final active = await manager.enqueue(owner: 'o', repo: 'r', url: '$_url?a', fileName: 'a.apk');

      await manager.clearCompleted();
      final state = container.read(downloadManagerProvider);
      expect(state.tasks.map((t) => t.id), [active]);
      expect(await File(path).exists(), isTrue);
      final rows = await DownloadTestEnv.database.query('download_tasks');
      expect(rows.map((r) => r['id']), [active]);
    });

    test('markInstallPrompted 只生效一次', () async {
      final id = await manager.enqueue(owner: 'o', repo: 'r', url: _url, fileName: 'a.apk');
      await manager.markInstallPrompted(id);
      expect(taskOf(id).installPrompted, isTrue);
      final before = container.read(downloadManagerProvider);
      await manager.markInstallPrompted(id);
      expect(identical(container.read(downloadManagerProvider), before), isTrue);
    });

    test('removeTasksForFile 取消并移除同一文件的任务', () async {
      final id = await manager.enqueue(owner: 'o', repo: 'r', url: _url, fileName: 'app.apk');
      final other = await manager.enqueue(owner: 'o', repo: 'r', url: '$_url?o', fileName: 'other.apk');
      await manager.removeTasksForFile(owner: 'o', repo: 'r', fileName: 'app.apk');
      final state = container.read(downloadManagerProvider);
      expect(state.tasks.map((t) => t.id), [other]);
      expect(DownloadTestEnv.backend.cancelled, [id]);
    });

    test('removeTasksForFile 也会取消已暂停的任务（后端仍保留着可继续的记录）', () async {
      final id = await manager.enqueue(owner: 'o', repo: 'r', url: _url, fileName: 'app.apk');
      await manager.pause(id);
      await manager.removeTasksForFile(owner: 'o', repo: 'r', fileName: 'app.apk');
      expect(container.read(downloadManagerProvider).tasks, isEmpty);
      expect(DownloadTestEnv.backend.cancelled, [id]);
    });

    test('claimInstallPrompt 只有第一次认领成功', () async {
      final id = await manager.enqueue(owner: 'o', repo: 'r', url: _url, fileName: 'a.apk');
      expect(manager.claimInstallPrompt(id), isTrue);
      expect(taskOf(id).installPrompted, isTrue);
      final before = container.read(downloadManagerProvider);
      expect(manager.claimInstallPrompt(id), isFalse, reason: '已标记过不再重复认领');
      expect(identical(container.read(downloadManagerProvider), before), isTrue);
      expect(manager.claimInstallPrompt('missing'), isFalse);
      // 兼容旧接口：重复标记没有副作用
      await manager.markInstallPrompted(id);
      expect(identical(container.read(downloadManagerProvider), before), isTrue);
    });
  });

  group('恢复', () {
    test('上次处于 running/queued 的任务恢复为 paused，并让后端暂停全部', () async {
      final running = DownloadTaskInfo(
        id: 'interrupted',
        owner: 'o',
        repo: 'r',
        url: _url,
        fileName: 'app.apk',
        releaseTag: 'v1',
        isApk: true,
        status: DownloadStatus.running,
        progress: 0.4,
        downloadedBytes: 40,
        totalBytes: 100,
        speedBytesPerSecond: 900,
        createdAt: DateTime(2026, 1, 1),
        localPath: DownloadTestEnv.tempDir.path,
      );
      await DownloadTestEnv.database.insert('download_tasks', {
        'id': running.id,
        'json': jsonEncode(running.toJson()),
      });
      container.dispose();
      // setUp 的容器已经恢复过一次（initialize 计为 1）；这里只统计新容器触发的恢复
      DownloadTestEnv.backend.initializeCalls = 0;
      container = ProviderContainer(overrides: DownloadTestEnv.overrides());
      manager = container.read(downloadManagerProvider.notifier);
      await manager.ready;
      final restored = taskOf(running.id);
      expect(restored.status, DownloadStatus.paused);
      expect(restored.progress, 0.4);
      expect(restored.speedBytesPerSecond, 0);
      expect(DownloadTestEnv.backend.pauseAllCalls, 1);
      expect(DownloadTestEnv.backend.initializeCalls, 1);
      final rows = await DownloadTestEnv.database.query('download_tasks');
      final stored = DownloadTaskInfo.fromJson(jsonDecode(rows.single['json'] as String) as Map<String, Object?>);
      expect(stored.status, DownloadStatus.paused);
    });

    test('恢复前到达的事件会在恢复后回放', () async {
      await DownloadTestEnv.database.insert('download_tasks', {
        'id': 'late',
        'json': jsonEncode(
          DownloadTaskInfo(
            id: 'late',
            owner: 'o',
            repo: 'r',
            url: _url,
            fileName: 'app.apk',
            releaseTag: 'v1',
            isApk: true,
            status: DownloadStatus.running,
            progress: 0,
            downloadedBytes: 0,
            totalBytes: 0,
            speedBytesPerSecond: 0,
            createdAt: DateTime(2026, 1, 1),
          ).toJson(),
        ),
      });
      container.dispose();
      container = ProviderContainer(overrides: DownloadTestEnv.overrides());
      manager = container.read(downloadManagerProvider.notifier);
      // 在 ready 触发恢复之前推送事件：应被缓存并在恢复后应用
      final ready = manager.ready;
      DownloadTestEnv.backend.emitStatus('late', DownloadBackendStatus.running);
      await ready;
      expect(taskOf('late').status, DownloadStatus.running);
    });

    test('verifying 状态且文件存在时重新校验', () async {
      final path = await DownloadTestEnv.createFile('o_r_v1_app.apk', _content.codeUnits);
      final verifying = DownloadTaskInfo(
        id: 'resume-verify',
        owner: 'o',
        repo: 'r',
        url: _url,
        fileName: 'app.apk',
        releaseTag: 'v1',
        isApk: true,
        status: DownloadStatus.verifying,
        progress: 1,
        downloadedBytes: 17,
        totalBytes: 17,
        speedBytesPerSecond: 0,
        createdAt: DateTime(2026, 1, 1),
        localPath: path,
        expectedSha256: sha256OfBytes(_content.codeUnits),
      );
      await DownloadTestEnv.database.insert('download_tasks', {
        'id': verifying.id,
        'json': jsonEncode(verifying.toJson()),
      });
      container.dispose();
      container = ProviderContainer(overrides: DownloadTestEnv.overrides());
      manager = container.read(downloadManagerProvider.notifier);
      await manager.ready;
      await settle();
      final done = taskOf(verifying.id);
      expect(done.status, DownloadStatus.completed);
      expect(done.sha256Verified, isTrue);
    });

    test('恢复失败后 ready 可以重试', () async {
      container.dispose();
      var failuresLeft = 1;
      final retrying = ProviderContainer(
        overrides: DownloadTestEnv.overrides(
          databaseOverride: localDatabaseProvider.overrideWith((ref) async {
            if (failuresLeft > 0) {
              failuresLeft--;
              throw StateError('数据库暂不可用');
            }
            return DownloadTestEnv.database;
          }),
        ),
      );
      addTearDown(retrying.dispose);
      final retryingManager = retrying.read(downloadManagerProvider.notifier);
      await expectLater(retryingManager.ready, throwsA(isA<StateError>()));
      await retryingManager.ready;
      expect(retrying.read(downloadManagerProvider).tasks, isEmpty);
    });
  });
}
