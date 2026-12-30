import 'dart:async';

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ming_store/core/download/apk_installer.dart';
import 'package:ming_store/core/download/download_manager.dart';
import 'package:ming_store/core/download/download_models.dart';
import 'package:ming_store/core/download/l10n/download_strings.dart';
import 'package:ming_store/features/downloads/l10n/downloads_strings.dart';
import 'package:ming_store/features/downloads/presentation/download_task_tile.dart';
import 'package:ming_store/features/downloads/presentation/downloads_page.dart';
import 'package:ming_store/features/downloads/presentation/downloads_summary.dart';
import 'package:ming_store/shared/widgets/app_state_views.dart';
import 'package:prism_ui/prism_ui.dart';

import 'package:ming_store/test/core/download/support/fake_download_manager.dart';
import 'package:ming_store/test/core/download/support/fake_installers.dart';
import 'package:ming_store/test/helpers/test_app.dart';

DownloadTaskInfo task(
  String id,
  DownloadStatus status, {
  String fileName = 'app.apk',
  double progress = 0.5,
  bool isApk = true,
  String? expectedSha256,
  bool sha256Verified = false,
}) {
  return DownloadTaskInfo(
    id: id,
    owner: 'ming',
    repo: id,
    url: 'https://github.com/ming/$id/releases/download/v1/app.apk',
    fileName: fileName,
    releaseTag: 'v1.0.0',
    isApk: isApk,
    status: status,
    progress: progress,
    downloadedBytes: (progress * 200).round(),
    totalBytes: 200,
    speedBytesPerSecond: status == DownloadStatus.running ? 1024 : 0,
    createdAt: DateTime(2026, 1, 1),
    localPath: '/tmp/$fileName',
    expectedSha256: expectedSha256,
    sha256Verified: sha256Verified,
  );
}

/// 按固定时长推进帧：既能走完对话框的弹性动画，又不会等待无限循环的指示器。
Future<void> settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  const sha = '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';

  Future<FakeDownloadManager> pumpPage(
    WidgetTester tester, {
    required DownloadManagerState state,
    Future<void> Function()? ready,
    List<Override> extraOverrides = const [],
  }) async {
    usePhoneWindowSize(tester);
    final manager = FakeDownloadManager(state);
    final overrides = <Override>[
      downloadManagerProvider.overrideWith(() => manager),
      downloadManagerReadyProvider.overrideWith((ref) => ready == null ? Future.value() : ready()),
      ...extraOverrides,
    ];
    await tester.pumpWidget(
      await buildTestApp(child: withNavigator(const DownloadsPage()), overrides: overrides),
    );
    await settle(tester);
    return manager;
  }

  testWidgets('恢复完成前显示 loading 态，完成后切换到空态', (tester) async {
    final completer = Completer<void>();
    await pumpPage(tester, state: DownloadManagerState.empty, ready: () => completer.future);
    expect(find.byType(LoadingView), findsOneWidget);
    expect(find.text(DownloadsStrings.pauseAll), findsNothing);
    completer.complete();
    await settle(tester);
    expect(find.byType(LoadingView), findsNothing);
    expect(find.text(DownloadsStrings.emptyMessage), findsOneWidget);
  });

  testWidgets('没有任务时显示空态', (tester) async {
    await pumpPage(tester, state: DownloadManagerState.empty);
    expect(find.byType(EmptyView), findsOneWidget);
    expect(find.text(DownloadsStrings.emptyMessage), findsOneWidget);
    expect(find.text(DownloadsStrings.title), findsOneWidget);
    expect(find.byType(DownloadsSummary), findsNothing);
  });

  testWidgets('恢复失败时显示 error 态', (tester) async {
    await pumpPage(
      tester,
      state: DownloadManagerState.empty,
      ready: () async => throw StateError('数据库不可用'),
    );
    expect(find.byType(ErrorView), findsOneWidget);
    expect(find.byType(EmptyView), findsNothing);
    expect(find.byType(DownloadsSummary), findsNothing);
  });

  testWidgets('列表展示每个任务的文件名、仓库、进度与状态', (tester) async {
    await pumpPage(
      tester,
      state: DownloadManagerState(
        tasks: [
          task('running', DownloadStatus.running),
          task('paused', DownloadStatus.paused, fileName: 'b.apk', progress: 0.25),
          task('done', DownloadStatus.completed, fileName: 'c.apk', progress: 1, expectedSha256: sha, sha256Verified: true),
        ],
      ),
    );
    expect(find.text('app.apk'), findsOneWidget);
    expect(find.text('ming/running · v1.0.0'), findsOneWidget);
    expect(find.text('50%'), findsOneWidget);
    expect(find.text('25%'), findsOneWidget);
    expect(find.text('100%'), findsOneWidget);
    expect(find.text(DownloadsStrings.completedCount(1, 3)), findsOneWidget);
    expect(find.text(DownloadsStrings.pause), findsOneWidget);
    expect(find.text(DownloadsStrings.resume), findsOneWidget);
    expect(find.text(DownloadsStrings.install), findsOneWidget);
    expect(find.text(DownloadsStrings.verified), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('按钮回调到达下载管理器', (tester) async {
    final manager = await pumpPage(
      tester,
      state: DownloadManagerState(
        tasks: [
          task('running', DownloadStatus.running),
          task('paused', DownloadStatus.paused, fileName: 'b.apk'),
        ],
      ),
    );
    await tester.tap(find.text(DownloadsStrings.pause));
    await tester.tap(find.text(DownloadsStrings.resume));
    await tester.tap(find.text(DownloadsStrings.pauseAll));
    await settle(tester);
    expect(manager.calls, ['pause:running', 'resume:paused', 'pauseAll']);
  });

  testWidgets('哈希不匹配的失败任务提供重新下载 / 放弃，放弃需确认', (tester) async {
    final manager = await pumpPage(
      tester,
      state: DownloadManagerState(
        tasks: [
          task('bad', DownloadStatus.failed, expectedSha256: sha).copyWith(sha256: 'f' * 64),
        ],
      ),
    );
    expect(find.text(DownloadsStrings.unverified), findsOneWidget);
    expect(find.text(DownloadsStrings.redownload), findsOneWidget);
    await tester.tap(find.text(DownloadsStrings.redownload));
    await settle(tester);
    expect(manager.calls, ['retry:bad']);

    await tester.tap(find.text(DownloadsStrings.discard));
    await settle(tester);
    expect(find.text(DownloadsStrings.discardTitle), findsOneWidget);
    expect(manager.calls, ['retry:bad'], reason: '确认前不执行放弃');
    await tester.tap(
      find.descendant(of: find.byType(AlertDialog), matching: find.text(DownloadsStrings.discard)),
    );
    await settle(tester);
    expect(manager.calls, ['retry:bad', 'discard:bad']);
    expect(find.text(DownloadsStrings.discardTitle), findsNothing);
  });

  testWidgets('普通失败任务提供重试 / 移除，已取消任务可重试', (tester) async {
    final manager = await pumpPage(
      tester,
      state: DownloadManagerState(
        tasks: [
          task('failed', DownloadStatus.failed, fileName: 'f.apk').copyWith(error: '网络错误'),
          task('cancelled', DownloadStatus.cancelled, fileName: 'x.apk'),
        ],
      ),
    );
    expect(find.text('网络错误'), findsOneWidget);
    expect(find.text(DownloadsStrings.unverified), findsNothing);
    expect(find.text(DownloadsStrings.redownload), findsNothing);
    expect(find.text(DownloadsStrings.retry), findsNWidgets(2));
    await tester.tap(find.text(DownloadsStrings.retry).first);
    await settle(tester);
    expect(manager.calls, ['retry:failed']);
  });

  testWidgets('清除已完成调用 clearCompleted', (tester) async {
    final manager = await pumpPage(
      tester,
      state: DownloadManagerState(
        tasks: [task('done', DownloadStatus.completed, fileName: 'c.apk', progress: 1)],
      ),
    );
    await tester.tap(find.text(DownloadsStrings.clearCompleted));
    await settle(tester);
    expect(manager.calls, ['clearCompleted']);
  });

  testWidgets('APK 下载完成时自动弹出安装确认，选择安装会调用安装器', (tester) async {
    final installer = FakeApkInstaller();
    final running = task('done', DownloadStatus.running);
    final manager = await pumpPage(
      tester,
      state: DownloadManagerState(tasks: [running]),
      extraOverrides: [apkInstallerProvider.overrideWith((ref) => installer)],
    );
    expect(find.text(DownloadStrings.installTitle), findsNothing);
    manager.emit(
      DownloadManagerState(
        tasks: [running.copyWith(status: DownloadStatus.completed, progress: 1, sha256Verified: true, localPath: '/tmp/done.apk')],
      ),
    );
    await settle(tester);
    expect(find.text(DownloadStrings.installTitle), findsOneWidget);
    expect(manager.calls, ['markInstallPrompted:done']);
    await tester.tap(
      find.descendant(of: find.byType(AlertDialog), matching: find.text(DownloadStrings.installButton)),
    );
    await settle(tester);
    expect(installer.installed, ['/tmp/done.apk']);
    expect(find.text(DownloadStrings.installTitle), findsNothing);
  });

  test('hashMismatch 判定：仅已算出哈希且未通过校验的失败任务', () {
    final mismatch = task('bad', DownloadStatus.failed, expectedSha256: sha).copyWith(sha256: 'f' * 64);
    expect(DownloadTaskTile(task: mismatch).hashMismatch, isTrue);
    final notYetHashed = task('bad', DownloadStatus.failed, expectedSha256: sha);
    expect(DownloadTaskTile(task: notYetHashed).hashMismatch, isFalse, reason: '尚未算出哈希');
    final verified = task('ok', DownloadStatus.failed, expectedSha256: sha, sha256Verified: true).copyWith(sha256: sha);
    expect(DownloadTaskTile(task: verified).hashMismatch, isFalse);
    final noChecksum = task('plain', DownloadStatus.failed).copyWith(sha256: 'f' * 64);
    expect(DownloadTaskTile(task: noChecksum).hashMismatch, isFalse, reason: '没有期望哈希');
  });
}
