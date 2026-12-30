import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

/// prism_ui 组件自身会展示的少量文案（文本选择菜单、密码显隐提示等）。
///
/// prism_ui 不内置任何语言包，需要宿主应用实现 [UiLocalizations] 并注册委托；
/// 这里按语言代码在中文与英文之间切换。
class AppUiLocalizations implements UiLocalizations {
  const AppUiLocalizations({required this.isEnglish});

  static const AppUiLocalizations zh = AppUiLocalizations(isEnglish: false);
  static const AppUiLocalizations en = AppUiLocalizations(isEnglish: true);

  /// 注册到 `PrismApp.localizationsDelegates` 的委托。
  static const LocalizationsDelegate<UiLocalizations> delegate =
      _AppUiLocalizationsDelegate();

  final bool isEnglish;

  @override
  String get back => isEnglish ? 'Back' : '返回';

  @override
  String get cancel => isEnglish ? 'Cancel' : '取消';

  @override
  String get clearSearch => isEnglish ? 'Clear search' : '清除搜索';

  @override
  String get close => isEnglish ? 'Close' : '关闭';

  @override
  String get copy => isEnglish ? 'Copy' : '复制';

  @override
  String get cut => isEnglish ? 'Cut' : '剪切';

  @override
  String get dialog => isEnglish ? 'Dialog' : '对话框';

  @override
  String get hidePassword => isEnglish ? 'Hide password' : '隐藏密码';

  @override
  String get more => isEnglish ? 'More' : '更多';

  @override
  String get noSearchResults => isEnglish ? 'No matching results' : '没有匹配的结果';

  @override
  String get paste => isEnglish ? 'Paste' : '粘贴';

  @override
  String get reset => isEnglish ? 'Reset' : '重置';

  @override
  String get select => isEnglish ? 'Select' : '选择';

  @override
  String get search => isEnglish ? 'Search' : '搜索';

  @override
  String get selectAll => isEnglish ? 'Select all' : '全选';

  @override
  String get showLess => isEnglish ? 'Collapse' : '收起';

  @override
  String get showMore => isEnglish ? 'Expand' : '展开';

  @override
  String get showPassword => isEnglish ? 'Show password' : '显示密码';

  @override
  String get sort => isEnglish ? 'Sort' : '排序';

  @override
  String get submit => isEnglish ? 'Submit' : '提交';
}

class _AppUiLocalizationsDelegate
    extends LocalizationsDelegate<UiLocalizations> {
  const _AppUiLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<UiLocalizations> load(Locale locale) =>
      SynchronousFuture<UiLocalizations>(
        locale.languageCode == 'en'
            ? AppUiLocalizations.en
            : AppUiLocalizations.zh,
      );

  @override
  bool shouldReload(_AppUiLocalizationsDelegate old) => false;
}
