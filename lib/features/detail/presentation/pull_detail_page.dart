import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ming_store/features/detail/l10n/detail_strings.dart';
import 'package:ming_store/features/detail/presentation/widgets/issue_detail_view.dart';
import 'package:ming_store/features/detail/presentation/widgets/repo_scaffold.dart';

/// 拉取请求详情页：正文 + 变更文件列表 + 评论。
class PullDetailPage extends ConsumerWidget {
  const PullDetailPage({
    super.key,
    required this.owner,
    required this.repo,
    required this.number,
  });

  final String owner;
  final String repo;
  final int number;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return RepoScaffold(
      title: '${DetailStrings.pullNumber} $number',
      body: IssueDetailView(
        owner: owner,
        repo: repo,
        number: number,
        isPull: true,
      ),
    );
  }
}
