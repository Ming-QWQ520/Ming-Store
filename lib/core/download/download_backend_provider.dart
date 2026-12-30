import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ming_store/core/download/background_downloader_backend.dart';
import 'package:ming_store/core/download/download_backend.dart';

/// 下载后端：生产环境使用 background_downloader，测试中可覆盖为伪实现。
final downloadBackendProvider = Provider<DownloadBackend>((ref) {
  final backend = BackgroundDownloaderBackend();
  ref.onDispose(backend.dispose);
  return backend;
});

/// 通知栏点击事件流（元素为被点击任务的 id）。
///
/// 原生侧点击通知会拉起 App；路由层可以监听此流跳转到下载管理页。
final downloadNotificationTapProvider = StreamProvider<String>((ref) {
  return ref.watch(downloadBackendProvider).events.whereType<
    DownloadNotificationTapEvent
  >().map((event) => event.taskId);
});
