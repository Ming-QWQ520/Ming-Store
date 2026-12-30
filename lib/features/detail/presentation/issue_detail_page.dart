import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ming_store/features/detail/l10n/detail_strings.dart';
import 'package:ming_store/features/detail/presentation/widgets/issue_detail_view.dart';
import 'package:ming_store/features/detail/presentation/widgets/repo_scaffold.dart';

/// 议题详情页。
class IssueDetailPage extends ConsumerWidget {
  const IssueDetailPage({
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
      title: '${DetailStrings.issueNumber} $number',
      body: IssueDetailView(
        owner: owner,
        repo: repo,
        number: number,
        isPull: false,
      ),
    );
  }
}
