import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ming_store/core/database/library_models.dart';
import 'package:ming_store/core/database/library_repository.dart';
import 'package:ming_store/core/download/download_backend.dart';
import 'package:ming_store/core/download/download_manager.dart';
import 'package:ming_store/core/download/download_models.dart';
import 'package:ming_store/core/download/hash_verifier.dart';
import 'package:ming_store/core/error/app_exception.dart';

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

  group('enqueue', () {
    test('入队后状态为 queued，地址经 gh-proxy 包装，记录已落库', () async {
      final id = await manager.enqueue(
        owner: 'o',
        repo: 'r',
        url: _url,
        fileName: 'app.apk',
        releaseTag: 'v1.0.0',
        isApk: true,
      );
      final task = taskOf(id);
      expect(task.status, DownloadStatus.queued);
      expect(task.isApk, isTrue);
      expect(task.localPath, endsWith('downloads/o_r_v1.0.0_app.apk'));
      expect(DownloadTestEnv.backend.enqueued, [id]);
      expect(DownloadTestEnv.backend.enqueuedUrls.single, 'https://gh-proxy.com/$_url');
      final rows = await DownloadTestEnv.database.query('download_tasks');
      expect(rows.single['id'], id);
    });

    test('关闭 gh-proxy 时使用原始地址', () async {
      container.dispose();
      container = ProviderContainer(overrides: DownloadTestEnv.overrides(useGhProxy: false));
      manager = container.read(downloadManagerProvider.notifier);
      await manager.enqueue(owner: 'o', repo: 'r', url: _url, fileName: 'app.apk');
      expect(DownloadTestEnv.backend.enqueuedUrls.single, _url);
    });

    test('同一地址的进行中任务不会重复入队', () async {
      final first = await manager.enqueue(owner: 'o', repo: 'r', url: _url, fileName: 'app.apk');
      final second = await manager.enqueue(owner: 'o', repo: 'r', url: _url, fileName: 'app.apk');
      expect(second, first);
      expect(DownloadTestEnv.backend.enqueued, hasLength(1));
    });

    test('同一地址只有已暂停的任务时继续该任务，而不是再建一个写同一文件的任务', () async {
      final first = await manager.enqueue(owner: 'o', repo: 'r', url: _url, fileName: 'app.apk');
      await manager.pause(first);
      final again = await manager.enqueue(owner: 'o', repo: 'r', url: _url, fileName: 'app.apk');
      expect(again, first);
      expect(taskOf(first).status, DownloadStatus.queued);
      expect(DownloadTestEnv.backend.enqueued, hasLength(1));
      expect(DownloadTestEnv.backend.resumed, [first]);
      expect(container.read(downloadManagerProvider).tasks, hasLength(1));
    });

    test('expectedSha256 被规范化为小写', () async {
      final id = await manager.enqueue(
        owner: 'o',
        repo: 'r',
        url: _url,
        fileName: 'app.apk',
        expectedSha256: '  ABCD ',
      );
      expect(taskOf(id).expectedSha256, 'abcd');
    });

    test('不同来源清洗后同名时追加短哈希', () async {
      await manager.enqueue(owner: 'a_b', repo: 'c', url: '$_url?1', fileName: 'app.apk');
      await manager.enqueue(owner: 'a', repo: 'b_c', url: '$_url?2', fileName: 'app.apk');
      final names = container
          .read(downloadManagerProvider)
          .tasks
          .map((t) => t.localPath!.split(Platform.pathSeparator).last)
          .toList();
      expect(names, contains('a_b_c_app.apk'));
      expect(names.where((n) => n.startsWith('a_b_c_app_')), hasLength(1));
    });
  });

  group('完成与校验', () {
    test('入队 → 进度 → 完成：写入 Library 并记录实际 SHA-256', () async {
      final expected = sha256OfBytes(_content.codeUnits);
      final id = await manager.enqueue(
        owner: 'o',
        repo: 'r',
        url: _url,
        fileName: 'app.apk',
        releaseTag: 'v1.0.0',
        isApk: true,
        expectedSha256: expected.toUpperCase(),
      );
      final path = await DownloadTestEnv.createFile('o_r_v1.0.0_app.apk', _content.codeUnits);
      expect(taskOf(id).localPath, path);

      final backend = DownloadTestEnv.backend;
      backend.emitStatus(id, DownloadBackendStatus.running);
      expect(taskOf(id).status, DownloadStatus.running);
      backend.emitProgress(id, 0.5, expectedFileSize: 100);
      await settle();
      final mid = taskOf(id);
      expect(mid.progress, 0.5);
      expect(mid.totalBytes, 100);
      expect(mid.downloadedBytes, 50);
      expect(mid.status, DownloadStatus.running);

      backend.emitStatus(id, DownloadBackendStatus.complete);
      await settle();
      final done = taskOf(id);
      expect(done.status, DownloadStatus.completed);
      expect(done.sha256, expected);
      expect(done.sha256Verified, isTrue);
      expect(done.isVerified, isTrue);
      expect(done.totalBytes, _content.length);

      final entries = await container.read(libraryRepositoryProvider).getAll();
      expect(entries, hasLength(1));
      final entry = entries.single;
      expect(entry.id, LibraryEntry.makeId('o', 'r', 'app.apk'));
      expect(entry.localPath, path);
      expect(entry.sha256, expected);
      expect(entry.releaseTag, 'v1.0.0');
      expect(entry.sizeBytes, _content.length);
      expect(entry.isApk, isTrue);
      expect(entry.sourceUrl, _url);
    });

    test('没有期望哈希时直接完成并记录实际哈希', () async {
      final id = await manager.enqueue(owner: 'o', repo: 'r', url: _url, fileName: 'a.apk');
      await DownloadTestEnv.createFile('o_r_a.apk', _content.codeUnits);
      DownloadTestEnv.backend.emitStatus(id, DownloadBackendStatus.complete);
      await settle();
      final done = taskOf(id);
      expect(done.status, DownloadStatus.completed);
      expect(done.needsVerification, isFalse);
      expect(done.isVerified, isTrue);
      expect(done.sha256, sha256OfBytes(_content.codeUnits));
    });

    test('哈希不匹配：状态为 failed，不写入 Library，文件保留供重新下载', () async {
      const mismatch = HashMismatchException(expected: 'x', actual: 'y');
      final id = await manager.enqueue(
        owner: 'o',
        repo: 'r',
        url: _url,
        fileName: 'app.apk',
        expectedSha256: '0' * 64,
      );
      final path = await DownloadTestEnv.createFile('o_r_app.apk', _content.codeUnits);
      DownloadTestEnv.backend.emitStatus(id, DownloadBackendStatus.complete);
      await settle();
      final failed = taskOf(id);
      expect(failed.status, DownloadStatus.failed);
      expect(failed.error, mismatch.userMessage);
      expect(failed.sha256Verified, isFalse);
      expect(failed.isVerified, isFalse);
      expect(failed.sha256, sha256OfBytes(_content.codeUnits));
      expect(await container.read(libraryRepositoryProvider).getAll(), isEmpty);
      expect(await File(path).exists(), isTrue);

      // 重新下载：重新入队并复用同一路径
      await manager.retry(id);
      expect(taskOf(id).status, DownloadStatus.queued);
      expect(taskOf(id).error, isNull);
      expect(DownloadTestEnv.backend.retried, [id]);

      // 放弃：删除记录与残留文件
      await manager.discard(id);
      expect(container.read(downloadManagerProvider).taskById(id), isNull);
      expect(await File(path).exists(), isFalse);
      final rows = await DownloadTestEnv.database.query('download_tasks');
      expect(rows, isEmpty);
    });

    test('下载完成但文件不存在时标记失败', () async {
      final id = await manager.enqueue(owner: 'o', repo: 'r', url: _url, fileName: 'x.apk');
      DownloadTestEnv.backend.emitStatus(id, DownloadBackendStatus.complete);
      await settle();
      expect(taskOf(id).status, DownloadStatus.failed);
      expect(taskOf(id).error, isNotNull);
    });

    test('新版本入库后删除旧版本文件', () async {
      final oldPath = await DownloadTestEnv.createFile('o_r_v1.0.0_app.apk', 'v1'.codeUnits);
      final repository = container.read(libraryRepositoryProvider);
      await repository.upsert(
        LibraryEntry(
          id: LibraryEntry.makeId('o', 'r', 'app.apk'),
          owner: 'o',
          repo: 'r',
          releaseTag: 'v1.0.0',
          fileName: 'app.apk',
          localPath: oldPath,
          sizeBytes: 2,
          sha256: 'old',
          downloadedAt: DateTime(2026, 1, 1),
          isApk: true,
          sourceUrl: _url,
        ),
      );
      final id = await manager.enqueue(
        owner: 'o',
        repo: 'r',
        url: _url.replaceFirst('v1.0.0', 'v2.0.0'),
        fileName: 'app.apk',
        releaseTag: 'v2.0.0',
      );
      final newPath = await DownloadTestEnv.createFile('o_r_v2.0.0_app.apk', 'v2'.codeUnits);
      DownloadTestEnv.backend.emitStatus(id, DownloadBackendStatus.complete);
      await settle();
      final entries = await repository.getAll();
      expect(entries, hasLength(1));
      expect(entries.single.localPath, newPath);
      expect(entries.single.releaseTag, 'v2.0.0');
      expect(await File(oldPath).exists(), isFalse);
    });
  });
}
