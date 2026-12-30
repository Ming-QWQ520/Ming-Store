import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ming_store/core/download/download_backend.dart';
import 'package:ming_store/core/download/download_backend_provider.dart';

/// 通知栏点击后对外壳发出的“打开下载管理页”请求。
class DownloadOpenRequest {
  const DownloadOpenRequest({this.taskId});

  /// 被点击的每任务通知对应的任务 id；来自汇总通知（点击通知主体）时为 null。
  final String? taskId;

  @override
  bool operator ==(Object other) =>
      other is DownloadOpenRequest && other.taskId == taskId;

  @override
  int get hashCode => taskId.hashCode;
}

/// “打开下载管理页”请求的中继。
///
/// 生产者只调用 [request]；外壳通过 [downloadOpenRequestProvider] 订阅。
/// 尚无订阅者时请求先缓冲，首个订阅者出现后一次性补发，
/// 因此 App 被通知冷启动时（路由树尚未建立）的点击不会丢失。
class DownloadOpenRequestRelay {
  DownloadOpenRequestRelay() {
    _controller.onListen = _flushPending;
  }

  final StreamController<DownloadOpenRequest> _controller =
      StreamController<DownloadOpenRequest>.broadcast();
  final List<DownloadOpenRequest> _pending = [];

  /// 请求流；由 [downloadOpenRequestProvider] 订阅。
  Stream<DownloadOpenRequest> get stream => _controller.stream;

  /// 发出一次打开请求。
  void request(DownloadOpenRequest request) {
    if (_controller.isClosed) return;
    if (_controller.hasListener) {
      _controller.add(request);
    } else {
      _pending.add(request);
    }
  }

  void dispose() {
    _pending.clear();
    unawaited(_controller.close());
  }

  void _flushPending() {
    if (_pending.isEmpty) return;
    final pending = List<DownloadOpenRequest>.of(_pending);
    _pending.clear();
    for (final request in pending) {
      _controller.add(request);
    }
  }
}

/// 请求中继；汇总通知与每任务通知的点击都写入这里。
final downloadOpenRequestRelayProvider = Provider<DownloadOpenRequestRelay>((
  ref,
) {
  final relay = DownloadOpenRequestRelay();
  ref.onDispose(relay.dispose);
  return relay;
});

/// 通知栏点击 → 打开下载管理页的统一请求流。
///
/// 同时覆盖两类通知：
/// - background_downloader 发出的每任务通知（由下载后端以 [DownloadNotificationTapEvent] 上报）；
/// - 本应用维护的汇总通知（点击通知主体，经 [downloadOpenRequestRelayProvider] 写入）。
///
/// 应用外壳接线方式（在 `build` 中）：
/// ```dart
/// ref.listen(downloadOpenRequestProvider, (previous, next) {
///   if (next.hasValue) context.go(RoutePaths.downloads);
/// });
/// ```
final downloadOpenRequestProvider = StreamProvider<DownloadOpenRequest>((
  ref,
) {
  final relay = ref.watch(downloadOpenRequestRelayProvider);
  final subscription = ref
      .watch(downloadBackendProvider)
      .events
      .where((event) => event is DownloadNotificationTapEvent)
      .cast<DownloadNotificationTapEvent>()
      .listen(
        (event) => relay.request(DownloadOpenRequest(taskId: event.taskId)),
      );
  ref.onDispose(subscription.cancel);
  return relay.stream;
});
