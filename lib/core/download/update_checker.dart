import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:ming_store/core/error/app_exception.dart';
import 'package:ming_store/core/providers/github_provider.dart';
import 'package:ming_store/core/database/library_models.dart';

part 'update_checker.g.dart';

/// 检查仓库的最新 Release，并与本地版本 [currentTag] 比较。
///
/// 任何错误（包括非 [AppException] 的异常与 [Error]）都不会让 Provider 进入 error 态，
/// 而是映射为 [UpdateCheckResult.error] 中的用户可读文案，调用方据此展示失败提示与重试入口。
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
  } catch (error, stackTrace) {
    // 网络 / 解析层之外的异常（如 StateError）同样是 Error 而非 Exception，统一包装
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
