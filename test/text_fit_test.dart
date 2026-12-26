import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:weather_app/src/data/user_data.dart';
import 'package:weather_app/src/data/weather_models.dart';
import 'package:weather_app/src/utils/language.dart';

import 'helpers.dart';

const _wideUnits = AppSettings(
  temp: TempUnit.fahrenheit,
  pressure: PressureUnit.mmhg,
  rain: RainUnit.inch,
);

final _list = find.byWidgetPredicate(
  (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
);

void main() {
  setUpAll(loadFonts);
  setUp(() => clock = () => fixedNow);
  tearDown(() => language = AppLanguage.vi);

  for (final lang in AppLanguage.values) {
    for (final width in const [320.0, 360.0]) {
      testWidgets('large text at width ${width.round()} in ${lang.name}: '
          'nothing is cut off or overlapping', (tester) async {
        final settings = _wideUnits.copyWith(language: lang);
        await openApp(
          tester,
          await testApp(
            user: UserData(places: const [hcm, hanoi], settings: settings),
            api: FakeOpenWeather(more: true),
          ),
          size: Size(width, 700),
          textScale: 1.3,
        );
        void check(String screen) =>
            expect(textProblems(tester), isEmpty, reason: screen);
        Future<void> tap(Finder finder) async {
          if (finder.evaluate().isEmpty) {
            await tester.scrollUntilVisible(
              finder,
              200,
              scrollable: _list.last,
            );
          }
          await Scrollable.ensureVisible(
            tester.element(finder.first),
            alignment: 0.5,
          );
          await tester.pumpAndSettle();
          await tester.tap(finder.first);
          await tester.pumpAndSettle();
        }

        for (var i = 0; i < 9; i++) {
          check('home, scroll $i');
          await tester.drag(_list.last, const Offset(0, -300));
          await tester.pumpAndSettle();
        }
        for (final (vi, en) in const [
          ('Lượng mưa', 'Precipitation'),
          ('Gió', 'Wind'),
        ]) {
          tester.state<ScrollableState>(_list.last).position.jumpTo(0);
          await tester.pumpAndSettle();
          await tap(find.text(tr(vi, en)));
          check('$en sheet');
          await tap(find.text('30'));
          check('$en sheet, later day');
          await tap(find.byTooltip(tr('Đóng', 'Close')));
        }
        await tap(find.byTooltip(tr('Bản đồ', 'Map')));
        await tester.pump(const Duration(seconds: 1));
        await tester.pumpAndSettle();
        check('map');
        await tap(find.text(tr('Xong', 'Done')));
        await tap(find.byTooltip(tr('Danh sách thành phố', 'City list')));
        check('city list');
        await tap(find.byTooltip(tr('Cài đặt', 'Settings')));
        check('settings');
        await tester.pumpWidget(const SizedBox());
      });
    }
  }
}
