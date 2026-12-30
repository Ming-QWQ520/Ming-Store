import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ming_store/app/theme/app_glyphs.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import 'package:ming_store/test/helpers/test_app.dart';

/// 本项目用到的全部图标（新增图标时同步补充）。
const List<Glyph> _all = <Glyph>[
  AppGlyphs.feed,
  AppGlyphs.search,
  AppGlyphs.download,
  AppGlyphs.library,
  AppGlyphs.settings,
  AppGlyphs.refresh,
  AppGlyphs.add,
  AppGlyphs.edit,
  AppGlyphs.delete,
  AppGlyphs.copy,
  AppGlyphs.close,
  AppGlyphs.check,
  AppGlyphs.checkCircle,
  AppGlyphs.more,
  AppGlyphs.moreCircle,
  AppGlyphs.openExternal,
  AppGlyphs.link,
  AppGlyphs.pin,
  AppGlyphs.arrowBack,
  AppGlyphs.arrowUp,
  AppGlyphs.arrowDown,
  AppGlyphs.chevronBack,
  AppGlyphs.chevronForward,
  AppGlyphs.chevronDown,
  AppGlyphs.chevronUp,
  AppGlyphs.star,
  AppGlyphs.fork,
  AppGlyphs.branch,
  AppGlyphs.pullRequest,
  AppGlyphs.issues,
  AppGlyphs.code,
  AppGlyphs.commit,
  AppGlyphs.actions,
  AppGlyphs.clock,
  AppGlyphs.language,
  AppGlyphs.verified,
  AppGlyphs.user,
  AppGlyphs.users,
  AppGlyphs.file,
  AppGlyphs.folder,
  AppGlyphs.warning,
  AppGlyphs.error,
  AppGlyphs.key,
  AppGlyphs.lock,
  AppGlyphs.eye,
  AppGlyphs.eyeOff,
  AppGlyphs.appsList,
  AppGlyphs.sort,
  AppGlyphs.filter,
  AppGlyphs.pause,
  AppGlyphs.play,
];

void main() {
  test('全部图标互不相同且都绘制在 24 网格内', () {
    expect(_all.toSet(), hasLength(_all.length));
    for (final glyph in _all) {
      expect(glyph.shapes, isNotEmpty);
      for (final shape in glyph.shapes) {
        final bounds = shape.path.getBounds();
        expect(bounds.left, greaterThanOrEqualTo(-1), reason: '$glyph $shape');
        expect(bounds.top, greaterThanOrEqualTo(-1), reason: '$glyph $shape');
        expect(bounds.right, lessThanOrEqualTo(25), reason: '$glyph $shape');
        expect(bounds.bottom, lessThanOrEqualTo(25), reason: '$glyph $shape');
      }
    }
  });

  testWidgets('每个图标都能以空心与实心两种填充绘制而不报错', (tester) async {
    usePhoneWindowSize(tester);
    await tester.pumpWidget(
      await buildTestApp(
        child: Surface(
          child: SingleChildScrollView(
            child: Wrap(
              children: <Widget>[
                for (final glyph in _all) ...<Widget>[
                  GlyphIcon(glyph, fill: 0),
                  GlyphIcon(glyph, fill: 1),
                ],
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(GlyphIcon), findsNWidgets(_all.length * 2));
    expect(tester.takeException(), isNull);
  });
}
