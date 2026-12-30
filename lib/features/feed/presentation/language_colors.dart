import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

import 'package:ming_store/features/feed/l10n/feed_strings.dart';

/// 语言筛选 Chip 的选项；`null` 表示全部。
const List<String?> feedLanguages = <String?>[
  null,
  'Dart',
  'Kotlin',
  'Python',
  'Rust',
  'TypeScript',
  'Go',
  'C++',
  'Java',
  'Swift',
];

/// Chip 显示文案。
String feedLanguageLabel(String? language) => switch (language) {
  null => FeedStrings.languageAll,
  'Dart' => FeedStrings.languageDart,
  'Kotlin' => FeedStrings.languageKotlin,
  'Python' => FeedStrings.languagePython,
  'Rust' => FeedStrings.languageRust,
  'TypeScript' => FeedStrings.languageTypeScript,
  'Go' => FeedStrings.languageGo,
  'C++' => FeedStrings.languageCpp,
  'Java' => FeedStrings.languageJava,
  'Swift' => FeedStrings.languageSwift,
  _ => language,
};

const Map<String, Color> _languageColors = <String, Color>{
  'Dart': Color(0xFF00B4AB),
  'Kotlin': Color(0xFFA97BFF),
  'Python': Color(0xFF3572A5),
  'Rust': Color(0xFFDEA584),
  'TypeScript': Color(0xFF3178C6),
  'JavaScript': Color(0xFFF1E05A),
  'Go': Color(0xFF00ADD8),
  'C': Color(0xFF555555),
  'C++': Color(0xFFF34B7D),
  'C#': Color(0xFF178600),
  'Java': Color(0xFFB07219),
  'Swift': Color(0xFFF05138),
  'Ruby': Color(0xFF701516),
  'PHP': Color(0xFF4F5D95),
  'Shell': Color(0xFF89E051),
  'HTML': Color(0xFFE34C26),
  'CSS': Color(0xFF563D7C),
  'Objective-C': Color(0xFF438EFF),
  'Scala': Color(0xFFC22D40),
  'Lua': Color(0xFF000080),
  'Elixir': Color(0xFF6E4A7E),
  'Haskell': Color(0xFF5E5086),
  'Zig': Color(0xFFEC915C),
  'Vue': Color(0xFF41B883),
  'Dockerfile': Color(0xFF384D54),
  'Jupyter Notebook': Color(0xFFDA5B0B),
};

/// 语言圆点颜色：来自 GitHub Linguist 的约定色，未知语言退回主题描边色。
Color languageColor(BuildContext context, String language) {
  final color = _languageColors[language];
  if (color != null) {
    return color;
  }
  return Theme.of(context).colorScheme.outline;
}

/// 语言名称前的彩色圆点。
class LanguageDot extends StatelessWidget {
  const LanguageDot({super.key, required this.language});

  final String language;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 10,
      height: 10,
      decoration: BoxDecoration(
        color: languageColor(context, language),
        shape: BoxShape.circle,
      ),
    );
  }
}
