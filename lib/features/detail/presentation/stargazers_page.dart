import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart';

import 'package:ming_store/core/network/github_models.dart';
import 'package:ming_store/shared/widgets/external_link.dart';
import 'package:ming_store/features/detail/data/repo_list_providers.dart';
import 'package:ming_store/features/detail/l10n/detail_strings.dart';
import 'package:ming_store/features/detail/presentation/widgets/paged_page.dart';
import 'package:ming_store/features/detail/presentation/widgets/repo_scaffold.dart';

/// Star 用户列表页（分页）。
class StargazersPage extends ConsumerWidget {
  const StargazersPage({super.key, required this.owner, required this.repo});

  final String owner;
  final String repo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = stargazersProvider(owner, repo);
    return PagedPage<GitHubUser>(
      title: DetailStrings.stargazers,
      state: ref.watch(provider),
      onRetry: () => ref.invalidate(provider),
      onLoadMore: () => ref.read(provider.notifier).loadMore(),
      emptyMessage: DetailStrings.noStargazers,
      itemBuilder: (context, user, index) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: Card(
          onPressed: () => openExternalLink(context, user.htmlUrl),
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          child: ListRow(
            leading: UserAvatar(url: user.avatarUrl),
            title: Text(user.login),
          ),
        ),
      ),
    );
  }
}
