import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:open_filex/open_filex.dart';

import 'package:ming_store/core/download/l10n/download_strings.dart';
import 'package:ming_store/core/error/app_exception.dart';

/// Android APK 的 MIME 类型。
const String apkMimeType = 'application/vnd.android.package-archive';

/// 通过系统安装器安装 APK（open_filex 负责生成 FileProvider 的 content URI）。
class ApkInstaller {
  const ApkInstaller();

  /// 打开 [localPath] 指向的 APK 的系统安装界面。
  ///
  /// 文件不存在或系统无法处理时抛出 [AppException]，文案可直接展示给用户。
  Future<void> install(String localPath) async {
    if (!await File(localPath).exists()) {
      throw const AppException(DownloadStrings.apkMissing);
    }
    final result = await OpenFilex.open(localPath, type: apkMimeType);
    switch (result.type) {
      case ResultType.done:
        return;
      case ResultType.fileNotFound:
        throw const AppException(DownloadStrings.apkMissing);
      case ResultType.noAppToOpen:
        throw const AppException(DownloadStrings.apkNoInstaller);
      case ResultType.permissionDenied:
        throw const AppException(DownloadStrings.apkInstallPermissionDenied);
      case ResultType.error:
        throw AppException(DownloadStrings.apkOpenErrorOf(result.message));
    }
  }
}

/// APK 安装器；测试中可覆盖为伪实现。
final apkInstallerProvider = Provider<ApkInstaller>((ref) => const ApkInstaller());

/// 用系统能识别该文件类型的应用打开文件。
class FileOpener {
  const FileOpener();

  Future<void> open(String localPath) async {
    if (!await File(localPath).exists()) {
      throw const AppException(DownloadStrings.fileMissingOnOpen);
    }
    final result = await OpenFilex.open(localPath);
    switch (result.type) {
      case ResultType.done:
        return;
      case ResultType.fileNotFound:
        throw const AppException(DownloadStrings.fileMissingOnOpen);
      case ResultType.noAppToOpen:
        throw const AppException(DownloadStrings.fileOpenNoApp);
      case ResultType.permissionDenied:
        throw const AppException(DownloadStrings.fileOpenPermissionDenied);
      case ResultType.error:
        throw AppException(DownloadStrings.fileOpenErrorOf(result.message));
    }
  }
}

/// 文件打开器；测试中可覆盖为伪实现。
final fileOpenerProvider = Provider<FileOpener>((ref) => const FileOpener());
