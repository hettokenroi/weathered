import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:weather_app/src/data/user_data.dart';
import 'package:weather_app/src/data/weather_models.dart';
import 'package:weather_app/src/utils/language.dart';

import 'helpers.dart';

/// Đơn vị có chữ dài nhất, để thử chỗ chật nhất.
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
      testWidgets('chữ to trên máy ngang ${width.round()}, tiếng ${lang.name}: '
          'không chữ nào bị cắt hay đè nhau', (tester) async {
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
          check('màn chính, lần cuộn $i');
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
          check('bảng $vi');
          await tap(find.text('30'));
          check('bảng $vi ngày xa');
          await tap(find.byTooltip(tr('Đóng', 'Close')));
        }
        await tap(find.byTooltip(tr('Bản đồ', 'Map')));
        await tester.pump(const Duration(seconds: 1));
        await tester.pumpAndSettle();
        check('bản đồ');
        await tap(find.text(tr('Xong', 'Done')));
        await tap(find.byTooltip(tr('Danh sách thành phố', 'City list')));
        check('danh sách');
        await tap(find.byTooltip(tr('Cài đặt', 'Settings')));
        check('cài đặt');
        await tester.pumpWidget(const SizedBox());
      });
    }
  }
}
