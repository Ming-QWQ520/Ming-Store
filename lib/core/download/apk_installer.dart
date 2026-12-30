import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:open_filex/open_filex.dart';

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
      throw const AppException('安装包不存在，请重新下载');
    }
    final result = await OpenFilex.open(localPath, type: apkMimeType);
    switch (result.type) {
      case ResultType.done:
        return;
      case ResultType.fileNotFound:
        throw const AppException('安装包不存在，请重新下载');
      case ResultType.noAppToOpen:
        throw const AppException('未找到可用的应用安装器');
      case ResultType.permissionDenied:
        throw const AppException(
          '没有安装应用的权限，请在系统设置中允许安装未知来源应用',
        );
      case ResultType.error:
        throw AppException('打开安装包失败：${result.message}');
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
      throw const AppException('文件不存在，可能已被删除');
    }
    final result = await OpenFilex.open(localPath);
    switch (result.type) {
      case ResultType.done:
        return;
      case ResultType.fileNotFound:
        throw const AppException('文件不存在，可能已被删除');
      case ResultType.noAppToOpen:
        throw const AppException('没有可以打开此文件的应用');
      case ResultType.permissionDenied:
        throw const AppException('没有读取此文件的权限');
      case ResultType.error:
        throw AppException('打开文件失败：${result.message}');
    }
  }
}

/// 文件打开器；测试中可覆盖为伪实现。
final fileOpenerProvider = Provider<FileOpener>((ref) => const FileOpener());
