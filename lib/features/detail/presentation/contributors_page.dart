import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart';

import 'package:ming_store/core/network/github_models.dart';
import 'package:ming_store/shared/widgets/external_link.dart';
import 'package:ming_store/features/detail/data/repo_list_providers.dart';
import 'package:ming_store/features/detail/l10n/detail_strings.dart';
import 'package:ming_store/features/detail/presentation/widgets/paged_page.dart';
import 'package:ming_store/features/detail/presentation/widgets/repo_scaffold.dart';

/// 贡献者列表页（分页「加载更多」）。
class ContributorsPage extends ConsumerWidget {
  const ContributorsPage({super.key, required this.owner, required this.repo});

  final String owner;
  final String repo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = contributorsProvider(owner, repo);
    return PagedPage<GitHubContributor>(
      title: DetailStrings.contributors,
      state: ref.watch(provider),
      onRetry: () => ref.invalidate(provider),
      onLoadMore: () => ref.read(provider.notifier).loadMore(),
      emptyMessage: DetailStrings.noContributors,
      itemBuilder: (context, contributor, index) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: Card(
          onPressed: () => openExternalLink(context, contributor.user.htmlUrl),
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          child: ListRow(
            leading: UserAvatar(url: contributor.user.avatarUrl),
            title: Text(contributor.user.login),
            subtitle: Text(DetailStrings.contributionsOf(contributor.contributions)),
          ),
        ),
      ),
    );
  }
}
