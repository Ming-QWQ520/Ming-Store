import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:ming_store/core/error/app_exception.dart';
import 'package:ming_store/core/network/github_api.dart';
import 'package:ming_store/core/providers/github_provider.dart';
import 'package:ming_store/core/database/library_models.dart';

part 'update_checker.g.dart';

/// 检查仓库的最新 Release，并与本地版本 [currentTag] 比较。
///
/// 网络错误不会让 Provider 进入 error 态，而是映射为 [UpdateCheckResult.error]
/// 中的用户可读文案，调用方据此展示失败提示与重试入口。
@riverpod
Future<UpdateCheckResult> updateCheck(
  Ref ref,
  String owner,
  String repo,
  String currentTag,
) async {
  try {
    final release = await ref.watch(githubApiProvider).getLatestRelease(owner, repo);
    return UpdateCheckResult(
      owner: owner,
      repo: repo,
      currentTag: currentTag,
      latestRelease: release,
    );
  } on AppException catch (error) {
    return UpdateCheckResult(
      owner: owner,
      repo: repo,
      currentTag: currentTag,
      latestRelease: null,
      error: error.userMessage,
    );
  } on Exception catch (error, stackTrace) {
    debugPrint('检查 $owner/$repo 更新失败：$error\n$stackTrace');
    return UpdateCheckResult(
      owner: owner,
      repo: repo,
      currentTag: currentTag,
      latestRelease: null,
      error: toAppException(error).userMessage,
    );
  }
}
