import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ming_store/core/database/library_repository.dart';
import 'package:ming_store/core/download/download_backend.dart';
import 'package:ming_store/core/download/download_manager.dart';
import 'package:ming_store/core/download/download_models.dart';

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

  group('后端异常与校验阶段', () {
    test('后端入队失败时任务标记为 failed，而不是停留在 queued', () async {
      final backend = DownloadTestEnv.backend;
      backend.enqueueError = StateError('下载任务入队失败：a.apk');
      final id = await manager.enqueue(owner: 'o', repo: 'r', url: _url, fileName: 'a.apk');
      expect(taskOf(id).status, DownloadStatus.failed);
      expect(taskOf(id).error, isNotNull);
      expect(backend.enqueued, isEmpty);
      final rows = await DownloadTestEnv.database.query('download_tasks');
      expect(rows.single['id'], id, reason: '失败状态同样落库');

      backend.enqueueError = null;
      await manager.retry(id);
      expect(taskOf(id).status, DownloadStatus.queued);
      expect(backend.retried, [id]);
    });

    test('继续任务时后端异常同样标记为 failed', () async {
      final backend = DownloadTestEnv.backend;
      final id = await manager.enqueue(owner: 'o', repo: 'r', url: _url, fileName: 'a.apk');
      await manager.pause(id);
      backend.resumeError = StateError('resume failed');
      await manager.resume(id);
      expect(taskOf(id).status, DownloadStatus.failed);
      expect(taskOf(id).error, isNotNull);
    });

    test('放弃已暂停的任务会同时取消后端记录', () async {
      final backend = DownloadTestEnv.backend;
      final id = await manager.enqueue(owner: 'o', repo: 'r', url: _url, fileName: 'a.apk');
      await manager.pause(id);
      await manager.discard(id);
      expect(container.read(downloadManagerProvider).taskById(id), isNull);
      expect(backend.cancelled, [id]);
    });

    test('暂停与全部暂停都不会作用于校验中的任务', () async {
      final backend = DownloadTestEnv.backend;
      await DownloadTestEnv.createFile('o_r_a.apk', _content.codeUnits);
      final verifying = await manager.enqueue(owner: 'o', repo: 'r', url: _url, fileName: 'a.apk');
      backend.emitStatus(verifying, DownloadBackendStatus.complete);
      expect(taskOf(verifying).status, DownloadStatus.verifying);
      final queued = await manager.enqueue(owner: 'o', repo: 'r', url: '$_url?q', fileName: 'q.apk');

      await manager.pause(verifying);
      expect(taskOf(verifying).status, DownloadStatus.verifying);
      expect(backend.paused, isEmpty);

      await manager.pauseAll();
      expect(taskOf(queued).status, DownloadStatus.paused);
      expect(taskOf(verifying).status, DownloadStatus.verifying);
      await settle();
      expect(taskOf(verifying).status, DownloadStatus.completed);
    });

    test('取消之后才到达的 complete 事件不会把任务置为完成', () async {
      final backend = DownloadTestEnv.backend;
      final id = await manager.enqueue(owner: 'o', repo: 'r', url: _url, fileName: 'a.apk');
      await DownloadTestEnv.createFile('o_r_a.apk', _content.codeUnits);
      await manager.cancel(id);
      backend.emitStatus(id, DownloadBackendStatus.complete);
      await settle();
      expect(taskOf(id).status, DownloadStatus.cancelled);
      expect(await container.read(libraryRepositoryProvider).getAll(), isEmpty);
    });

    test('已完成任务再次收到 complete 事件时不会重新进入校验', () async {
      final backend = DownloadTestEnv.backend;
      final id = await manager.enqueue(owner: 'o', repo: 'r', url: _url, fileName: 'a.apk');
      await DownloadTestEnv.createFile('o_r_a.apk', _content.codeUnits);
      backend.emitStatus(id, DownloadBackendStatus.complete);
      await settle();
      expect(taskOf(id).status, DownloadStatus.completed);

      backend.emitStatus(id, DownloadBackendStatus.complete);
      expect(taskOf(id).status, DownloadStatus.completed);
      await settle();
      expect(taskOf(id).status, DownloadStatus.completed);
      expect(await container.read(libraryRepositoryProvider).getAll(), hasLength(1));
    });
  });
}
