import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

import 'package:ming_store/core/network/github_api.dart';
import 'package:ming_store/features/detail/l10n/detail_strings.dart';

/// 议题 / 拉取请求列表页共用的筛选面板：状态、标签（仅议题）、排序。
class IssueFilterPanel extends StatelessWidget {
  const IssueFilterPanel({
    super.key,
    required this.state,
    required this.sort,
    required this.onStateChanged,
    required this.onSortChanged,
    this.labels,
    this.onLabelsChanged,
  });

  final IssueStateFilter state;
  final IssueSort sort;
  final ValueChanged<IssueStateFilter> onStateChanged;
  final ValueChanged<IssueSort> onSortChanged;

  /// 标签筛选输入；为 null 时不显示（拉取请求列表不支持标签）。
  final String? labels;
  final ValueChanged<String>? onLabelsChanged;

  static String stateLabel(IssueStateFilter state) => switch (state) {
    IssueStateFilter.open => DetailStrings.open,
    IssueStateFilter.closed => DetailStrings.closed,
    IssueStateFilter.all => DetailStrings.all,
  };

  static String sortLabel(IssueSort sort) => switch (sort) {
    IssueSort.created => DetailStrings.sortNewest,
    IssueSort.updated => DetailStrings.sortRecentlyUpdated,
    IssueSort.comments => DetailStrings.sortMostCommented,
  };

  @override
  Widget build(BuildContext context) {
    final caption = AppTextStyle.footnote.of(context).copyWith(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 12,
      children: [
        SegmentedControl<IssueStateFilter>(
          segments: const [
            (IssueStateFilter.open, DetailStrings.open),
            (IssueStateFilter.closed, DetailStrings.closed),
            (IssueStateFilter.all, DetailStrings.all),
          ],
          value: state,
          onChanged: onStateChanged,
        ),
        if (labels != null && onLabelsChanged != null) ...[
          SearchField(
            key: const Key('label-filter'),
            hintText: DetailStrings.labelFilterHint,
            autocorrect: false,
            onChanged: onLabelsChanged,
          ),
          const SizedBox(height: 4),
        ],
        Text(DetailStrings.sortLabelCaption, style: caption),
        SegmentedControl<IssueSort>(
          segments: const [
            (IssueSort.created, DetailStrings.sortNewest),
            (IssueSort.updated, DetailStrings.sortRecentlyUpdated),
            (IssueSort.comments, DetailStrings.sortMostCommented),
          ],
          value: sort,
          onChanged: onSortChanged,
        ),
      ],
    );
  }
}
