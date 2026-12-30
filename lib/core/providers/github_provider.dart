import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ming_store/core/network/dio_provider.dart';
import 'package:ming_store/core/network/github_api.dart';
import 'package:ming_store/core/network/github_api_impl.dart';
import 'package:ming_store/core/providers/settings_provider.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'github_provider.g.dart';

/// GitHub API 客户端。
///
/// 只在令牌或 gh-proxy 开关变化时重建（主题、灵动岛等设置变化不应触发重新请求），
/// 因此按这两个字段 `select`，而不是监听整个设置对象。
@Riverpod(keepAlive: true)
GitHubApi githubApi(Ref ref) {
  final dio = ref.watch(dioProvider);
  final (token, useGhProxy) = ref.watch(
    settingsProvider.select((s) => (s.githubToken, s.useGhProxy)),
  );
  return GitHubApiImpl(dio: dio, token: token, useGhProxy: useGhProxy);
}
