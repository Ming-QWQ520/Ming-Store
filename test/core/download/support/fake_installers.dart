import 'package:ming_store/core/download/apk_installer.dart';

/// 记录调用、不触碰系统的安装器 / 文件打开器。
class FakeApkInstaller extends ApkInstaller {
  FakeApkInstaller({this.error});

  final List<String> installed = [];
  final Object? error;

  @override
  Future<void> install(String localPath) async {
    if (error != null) throw error!;
    installed.add(localPath);
  }
}

class FakeFileOpener extends FileOpener {
  final List<String> opened = [];

  @override
  Future<void> open(String localPath) async {
    opened.add(localPath);
  }
}
