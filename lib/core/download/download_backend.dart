import 'package:ming_store/core/download/download_models.dart';

/// 下载后端上报的状态（与具体平台无关）。
enum DownloadBackendStatus {
  /// 已交给系统队列，等待开始。
  enqueued,

  /// 传输中。
  running,

  /// 已暂停。
  paused,

  /// 文件下载完成（尚未校验）。
  complete,

  /// 失败。
  failed,

  /// 已取消。
  canceled,

  /// 地址不存在（HTTP 404）。
  notFound,

  /// 失败后等待自动重试。
  waitingToRetry,
}

/// 下载后端产生的事件基类：状态变化、进度变化、通知栏点击。
sealed class DownloadBackendEvent {
  const DownloadBackendEvent({required this.taskId});

  /// 对应 [DownloadTaskInfo.id]。
  final String taskId;
}

/// 任务状态变化。
class DownloadStatusEvent extends DownloadBackendEvent {
  const DownloadStatusEvent({
    required super.taskId,
    required this.status,
    this.failureReason,
    this.httpStatusCode,
  });

  final DownloadBackendStatus status;

  /// 失败原因的分类（仅 [DownloadBackendStatus.failed] 时有意义），
  /// 用于拼装用户可读的失败文案，不包含原始技术细节。
  final DownloadFailureReason? failureReason;

  /// 服务端返回的 HTTP 状态码（仅 [DownloadFailureReason.http] 时有意义）。
  final int? httpStatusCode;
}

/// 任务进度变化。
class DownloadProgressEvent extends DownloadBackendEvent {
  const DownloadProgressEvent({
    required super.taskId,
    required this.progress,
    this.expectedFileSize = -1,
    this.networkSpeedBytesPerSecond,
  });

  /// 0–1。
  final double progress;

  /// 服务端声明的总字节数；未知时为 -1。
  final int expectedFileSize;

  /// 下载器自己估算的速度（字节/秒）；未知时为 null。
  final double? networkSpeedBytesPerSecond;
}

/// 用户点击了通知栏。
class DownloadNotificationTapEvent extends DownloadBackendEvent {
  const DownloadNotificationTapEvent({required super.taskId});
}

/// 下载失败的分类，用于映射为用户可读文案。
enum DownloadFailureReason {
  /// 服务端返回了错误状态码。
  http,

  /// 网络连接失败或超时。
  connection,

  /// 本地文件系统读写失败（如空间不足）。
  storage,

  /// 地址无效。
  url,

  /// 恢复下载失败（临时文件丢失等）。
  resume,

  /// 其他错误。
  general,
}

/// 通知栏文案；标题与正文支持下载器的占位符
///（`{filename}`、`{progress}`、`{networkSpeed}`、`{timeRemaining}`）。
class DownloadNotificationText {
  const DownloadNotificationText({
    required this.runningTitle,
    required this.runningBody,
    required this.completeTitle,
    required this.completeBody,
    required this.pausedTitle,
    required this.pausedBody,
    required this.errorTitle,
    required this.errorBody,
  });

  final String runningTitle;
  final String runningBody;
  final String completeTitle;
  final String completeBody;
  final String pausedTitle;
  final String pausedBody;
  final String errorTitle;
  final String errorBody;
}

/// 平台无关的下载后端抽象。
///
/// 上层只依赖这个接口，因此下载流程可以在不触碰原生插件的情况下被完整测试；
/// [DownloadTaskInfo] 是任务在应用层的完整描述，后端按需取用。
abstract class DownloadBackend {
  /// 状态与进度事件流（广播流，可被多个监听者订阅）。
  Stream<DownloadBackendEvent> get events;

  /// 初始化后端（注册回调、配置前台服务等）。幂等，可重复调用。
  Future<void> initialize();

  /// 配置通知栏展示。
  Future<void> configureNotifications(DownloadNotificationText text);

  /// 申请运行时权限（Android 13+ 的通知权限）；失败不阻塞下载。
  Future<void> requestPermissions();

  /// 把任务交给后端；[proxiedUrl] 为经过 gh-proxy 包装后的实际下载地址。
  Future<void> enqueue(DownloadTaskInfo task, String proxiedUrl);

  /// 暂停任务。
  Future<void> pause(DownloadTaskInfo task);

  /// 继续任务；若后端没有可恢复的数据，应退化为重新入队。
  Future<void> resume(DownloadTaskInfo task, String proxiedUrl);

  /// 取消任务。
  Future<void> cancel(String taskId);

  /// 重新下载：优先从断点继续（复用后端按 taskId 保存的已下载部分），
  /// 没有可恢复的数据时应取消残留任务后重新入队。
  Future<void> retry(DownloadTaskInfo task, String proxiedUrl);

  /// 暂停本应用全部进行中的任务。
  Future<void> pauseAll();

  /// 继续本应用全部已暂停的任务。
  Future<void> resumeAll();

  /// 释放资源。
  void dispose();
}
