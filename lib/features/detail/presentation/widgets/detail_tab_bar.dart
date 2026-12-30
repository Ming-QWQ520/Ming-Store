import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

import 'package:ming_store/features/detail/l10n/detail_strings.dart';

/// 详情页的 Tab。
enum DetailTab {
  readme(DetailStrings.tabReadme),
  code(DetailStrings.tabCode),
  commits(DetailStrings.tabCommits),
  issues(DetailStrings.tabIssues),
  pulls(DetailStrings.tabPulls),
  actions(DetailStrings.tabActions),
  contributors(DetailStrings.tabContributors),
  watchers(DetailStrings.tabWatchers);

  const DetailTab(this.label);

  final String label;
}

/// 详情页 Tab 行：跟随 [TabController]（点击与左右滑动都会同步选中态）。
class DetailTabBar extends StatelessWidget {
  const DetailTabBar({super.key, required this.controller});

  final TabController controller;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) => ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        children: [
          for (final (index, tab) in DetailTab.values.indexed)
            Padding(
              padding: const EdgeInsets.only(right: 8, top: 4, bottom: 4),
              child: Chip(
                key: ValueKey<String>('detail-tab-${tab.name}'),
                label: tab.label,
                selected: controller.index == index,
                onPressed: () => controller.animateTo(index),
              ),
            ),
        ],
      ),
    );
  }
}
