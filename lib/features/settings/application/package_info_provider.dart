import 'package:package_info_plus/package_info_plus.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'package_info_provider.g.dart';

/// 当前应用的包信息（版本号、构建号），用于设置页“关于”分组。
@riverpod
Future<PackageInfo> packageInfo(Ref ref) => PackageInfo.fromPlatform();
