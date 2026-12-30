import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ming_store/core/database/library_models.dart';
import 'package:ming_store/core/database/library_repository.dart';
import 'package:ming_store/core/download/apk_installer.dart';
import 'package:ming_store/core/download/download_manager.dart';
import 'package:ming_store/core/download/download_models.dart';
import 'package:ming_store/core/download/l10n/update_strings.dart';
import 'package:ming_store/core/download/release_checksums.dart';
import 'package:ming_store/core/download/update_checker.dart';
import 'package:ming_store/core/network/github_models.dart';
import 'package:ming_store/features/library/l10n/library_strings.dart';
import 'package:ming_store/features/library/presentation/library_page.dart';
import 'package:ming_store/shared/widgets/app_state_views.dart';
import 'package:prism_ui/prism_ui.dart';

import '../../core/download/support/fake_download_manager.dart';
import '../../core/download/support/fake_installers.dart';
import '../../helpers/test_app.dart';
import './support/in_memory_library_repository.dart';

LibraryEntry entry(
  String owner,
  String repo,
  String fileName, {
  String tag = 'v1.0.0',
  bool isApk = true,
  DateTime? downloadedAt,
  String localPath = '/tmp/file',
}) {
  return LibraryEntry(
    id: LibraryEntry.makeId(owner, repo, fileName),
    owner: owner,
    repo: repo,
    releaseTag: tag,
    fileName: fileName,
    localPath: localPath,
    sizeBytes: 2048,
    sha256: 'abcdef0123456789abcdef0123456789abcdef0123456789',
    downloadedAt: downloadedAt ?? DateTime(2026, 1, 1),
    isApk: isApk,
    sourceUrl: 'https://github.com/$owner/$repo/releases/download/$tag/$fileName',
  );
}

ReleaseInfo latestRelease(String tag) => ReleaseInfo(
  tagName: tag,
  name: 'Release $tag',
  body: '- 修复若干问题',
  htmlUrl: 'https://github.com/ming/app/releases/tag/$tag',
  publishedAt: DateTime(2026, 2, 1),
  prerelease: false,
  draft: false,
  assets: [
    ReleaseAsset(
      id: 1,
      name: 'app.apk',
      size: 2048,
      downloadUrl: 'https://github.com/ming/app/releases/download/$tag/app.apk',
      contentType: 'application/vnd.android.package-archive',
      createdAt: DateTime(2026, 2, 1),
      downloadCount: 0,
    ),
  ],
);

Future<void> settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
}

/// 推进包含真实文件 IO 的页面流程。
///
/// testWidgets 的测试体运行在 FakeAsync 中：dart:io 的完成回调要等真实事件循环，
/// 而它的后续微任务又只能由 pump 送回。因此每一轮先用 runAsync 让出事件循环，
/// 再用 settle 把完成回调之后的状态变化与重建跑完。
Future<void> settleIo(WidgetTester tester, {int rounds = 6}) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await settle(tester);
  }
}

void main() {
  late InMemoryLibraryRepository repository;
  late FakeDownloadManager manager;

  /// [hasUpdateFor] 返回 true 的仓库会被报告为有新版本；[checksumsFor] 决定校验表的来源。
  Future<void> pumpPage(
    WidgetTester tester, {
    required List<LibraryEntry> entries,
    bool Function(String owner, String repo)? hasUpdateFor,
    Future<Map<String, String>> Function(ReleaseInfo release)? checksumsFor,
    List<Override> extraOverrides = const [],
  }) async {
    usePhoneWindowSize(tester);
    repository = InMemoryLibraryRepository(entries);
    manager = FakeDownloadManager(DownloadManagerState.empty);
    final overrides = <Override>[
      libraryRepositoryProvider.overrideWith((ref) => repository),
      libraryEntriesProvider.overrideWith((ref) async => repository.getAll()),
      downloadManagerProvider.overrideWith(() => manager),
      downloadManagerReadyProvider.overrideWith((ref) async {}),
      releaseChecksumsProvider.overrideWith(
        (ref, release) => checksumsFor == null
            ? Future.value({'app.apk': 'abc'})
            : checksumsFor(release),
      ),
      updateCheckProvider.overrideWith((ref, args) async {
        final hasUpdate = hasUpdateFor?.call(args.$1, args.$2) ?? false;
        return UpdateCheckResult(
          owner: args.$1,
          repo: args.$2,
          currentTag: args.$3,
          latestRelease: hasUpdate ? latestRelease('v2.0.0') : null,
        );
      }),
      ...extraOverrides,
    ];
    await tester.pumpWidget(
      await buildTestApp(child: withNavigator(const LibraryPage()), overrides: overrides),
    );
    await settle(tester);
  }

  testWidgets('按仓库分组渲染，显示本地版本、文件信息与操作', (tester) async {
    await pumpPage(
      tester,
      entries: [
        entry('ming', 'app', 'app.apk'),
        entry('ming', 'app', 'README.zip', isApk: false, tag: 'v1.0.0'),
        entry('other', 'tool', 'tool.apk', tag: 'v0.5.0'),
      ],
    );
    expect(find.text('ming/app'), findsOneWidget);
    expect(find.text('other/tool'), findsOneWidget);
    expect(find.text(LibraryStrings.localVersionOf('v1.0.0') + ' · 2 个文件'), findsOneWidget);
    expect(find.text(LibraryStrings.localVersionOf('v0.5.0') + ' · 1 个文件'), findsOneWidget);
    expect(find.text('app.apk'), findsOneWidget);
    expect(find.text('README.zip'), findsOneWidget);
    expect(find.text('tool.apk'), findsOneWidget);
    expect(find.text(LibraryStrings.upToDate), findsNWidgets(2));
    expect(find.text(LibraryStrings.install), findsNWidgets(2));
    expect(find.text(LibraryStrings.open), findsOneWidget);
    expect(find.text(LibraryStrings.delete), findsNWidgets(3));
    expect(find.textContaining('SHA-256 abcdef012345'), findsNWidgets(3));
    expect(tester.takeException(), isNull);
  });

  testWidgets('空态', (tester) async {
    await pumpPage(tester, entries: const []);
    expect(find.byType(EmptyView), findsOneWidget);
    expect(find.text(LibraryStrings.emptyMessage), findsOneWidget);
    expect(find.text(LibraryStrings.checkAllUpdates), findsOneWidget);
  });

  testWidgets('有更新时显示新版本标记与更新按钮', (tester) async {
    await pumpPage(
      tester,
      entries: [entry('ming', 'app', 'app.apk')],
      hasUpdateFor: (owner, repo) => owner == 'ming',
    );
    expect(find.text(LibraryStrings.updateOf('v2.0.0')), findsOneWidget);
    expect(find.text(LibraryStrings.update), findsOneWidget);
    expect(find.text(LibraryStrings.upToDate), findsNothing);
  });

  testWidgets('点击更新先弹确认框，确认后才入队下载并带上校验值', (tester) async {
    await pumpPage(
      tester,
      entries: [entry('ming', 'app', 'app.apk')],
      hasUpdateFor: (owner, repo) => true,
    );
    await tester.tap(find.text(LibraryStrings.update));
    await settle(tester);
    expect(find.text(UpdateStrings.dialogTitle), findsOneWidget);
    expect(find.text(UpdateStrings.versionLine.replaceFirst('{current}', 'v1.0.0').replaceFirst('{latest}', 'v2.0.0')), findsOneWidget);
    expect(find.textContaining('app.apk'), findsWidgets);
    expect(manager.calls, isEmpty, reason: '确认前不下载');

    await tester.tap(
      find.descendant(of: find.byType(AlertDialog), matching: find.text(UpdateStrings.confirmButton)),
    );
    await settle(tester);
    expect(manager.calls, ['enqueue:ming/app/app.apk@v2.0.0:abc']);
    expect(find.text(UpdateStrings.dialogTitle), findsNothing);
  });

  testWidgets('取消更新不下载', (tester) async {
    await pumpPage(
      tester,
      entries: [entry('ming', 'app', 'app.apk')],
      hasUpdateFor: (owner, repo) => true,
    );
    await tester.tap(find.text(LibraryStrings.update));
    await settle(tester);
    await tester.tap(
      find.descendant(of: find.byType(AlertDialog), matching: find.text(UpdateStrings.cancelButton)),
    );
    await settle(tester);
    expect(manager.calls, isEmpty);
  });

  testWidgets('校验值在确认之后才返回时仍会带上，等待期间校验表 Provider 不会被回收', (tester) async {
    // 校验文件需要联网获取，通常在用户阅读确认框之后才返回；
    // releaseChecksumsProvider 是 autoDispose 的，若读取 .future 后不再有监听者，
    // 它会在请求返回前被销毁并让更新流程以 ProviderDisposedException 中断
    final checksums = Completer<Map<String, String>>();
    await pumpPage(
      tester,
      entries: [entry('ming', 'app', 'app.apk')],
      hasUpdateFor: (owner, repo) => true,
      checksumsFor: (release) => checksums.future,
    );
    await tester.tap(find.text(LibraryStrings.update));
    await settle(tester);
    await tester.tap(
      find.descendant(of: find.byType(AlertDialog), matching: find.text(UpdateStrings.confirmButton)),
    );
    await settle(tester);
    expect(manager.calls, isEmpty, reason: '校验值尚未返回，先不入队');

    checksums.complete({'app.apk': 'abc'});
    await settle(tester);
    expect(manager.calls, ['enqueue:ming/app/app.apk@v2.0.0:abc']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('校验表中的文件名带目录前缀时仍能匹配到资产', (tester) async {
    await pumpPage(
      tester,
      entries: [entry('ming', 'app', 'app.apk')],
      hasUpdateFor: (owner, repo) => true,
      checksumsFor: (release) async => {'dist/app.apk': 'abc'},
    );
    await tester.tap(find.text(LibraryStrings.update));
    await settle(tester);
    await tester.tap(
      find.descendant(of: find.byType(AlertDialog), matching: find.text(UpdateStrings.confirmButton)),
    );
    await settle(tester);
    expect(manager.calls, ['enqueue:ming/app/app.apk@v2.0.0:abc']);
  });

  testWidgets('删除需确认：删除记录、取消对应下载任务并删除文件', (tester) async {
    // dart:io 的真实异步操作必须放进 runAsync，否则 FakeAsync 下测试体会一直等待
    final dir = (await tester.runAsync(
      () => Directory.systemTemp.createTemp('ming_store_library_test'),
    ))!;
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/app.apk');
    await tester.runAsync(() => file.writeAsString('apk'));
    final target = entry('ming', 'app', 'app.apk', downloadedAt: DateTime(2026, 1, 2), localPath: file.path);
    await pumpPage(tester, entries: [target, entry('other', 'tool', 'tool.apk')]);

    await tester.tap(find.text(LibraryStrings.delete).first);
    await settle(tester);
    expect(find.text(LibraryStrings.deleteTitle), findsOneWidget);
    expect(find.text(LibraryStrings.deleteMessageOf('app.apk')), findsOneWidget);
    expect(repository.deleted, isEmpty, reason: '确认前不删除');

    await tester.tap(
      find.descendant(of: find.byType(AlertDialog), matching: find.text(LibraryStrings.deleteConfirm)),
    );
    // 确认后的删除流程会访问磁盘（检查并删除文件）
    await settleIo(tester);
    expect(repository.deleted, [target.id]);
    expect(manager.calls, ['removeTasksForFile:ming/app/app.apk']);
    expect(await tester.runAsync(file.exists), isFalse);
    expect(find.text(LibraryStrings.deleteTitle), findsNothing);
    expect(find.text('tool.apk'), findsOneWidget);
  });

  testWidgets('安装按钮经确认后调用安装器', (tester) async {
    final installer = FakeApkInstaller();
    await pumpPage(
      tester,
      entries: [entry('ming', 'app', 'app.apk')],
      extraOverrides: [apkInstallerProvider.overrideWith((ref) => installer)],
    );
    await tester.tap(find.text(LibraryStrings.install));
    await settle(tester);
    expect(installer.installed, isEmpty, reason: '确认前不安装');
    await tester.tap(find.text('安装').last);
    await settle(tester);
    expect(installer.installed, ['/tmp/file']);
  });
}
