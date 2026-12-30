/// 更新流程中的中文文案。
abstract final class UpdateStrings {
  static const String dialogTitle = '发现新版本';
  static const String versionLine = '本地版本 {current} → 最新版本 {latest}';
  static const String assetsTitle = '将下载以下文件：';
  static const String checksumNote =
      '若发布方提供了校验文件，下载完成后会自动校验 SHA-256，校验通过后再提示安装。';
  static const String cancelButton = '取消';
  static const String confirmButton = '更新';
  static const String noAssetsTitle = '没有可下载的文件';
  static const String noAssetsMessage = '这个 Release 没有提供可下载的附件。';
  static const String okButton = '知道了';
}
