import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:weather_app/src/data/open_meteo.dart';
import 'package:weather_app/src/data/user_data.dart';
import 'package:weather_app/src/data/weather_models.dart';
import 'package:weather_app/src/screens/moon_sheet.dart';
import 'package:weather_app/src/utils/language.dart';
import 'package:weather_app/src/utils/metrics.dart';
import 'package:weather_app/src/utils/moon.dart';
import 'package:weather_app/src/utils/weather_text.dart';
import 'package:weather_app/src/widgets/forecast_layer.dart';
import 'package:weather_app/src/widgets/sky.dart';
import 'package:weather_app/src/widgets/weather_map.dart';
import 'package:weather_app/src/widgets/zoom_route.dart';

import 'helpers.dart';

const units = Units(AppSettings());

WeatherReport fullReport() =>
    WeatherReport.fromApi(oneCall(), airJson, openMeteo());

final list = find.byWidgetPredicate(
  (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
);

void main() {
  setUpAll(loadFonts);
  setUp(() => clock = () => fixedNow);

  group('merging the two forecast sources', () {
    test('covers 10 days with consecutive, unique hours', () {
      final data = fullReport();
      expect(data.hasMore, isTrue);
      expect(data.upcomingDays, hasLength(10));
      final hours = data.allHours;
      for (var i = 1; i < hours.length; i++) {
        expect(
          hours[i].time.difference(hours[i - 1].time),
          const Duration(hours: 1),
        );
      }
      expect(hours.first.time, DateTime.utc(2026, 12, 24));
    });

    test('temperature does not jump where the sources meet', () {
      final data = fullReport();
      final index = data.allHours.indexWhere((hour) => hour.measured);
      final before = data.allHours[index - 1], after = data.allHours[index];
      expect((before.temp - after.temp).abs(), lessThan(2));
    });

    test('today includes past hours and visibility above 10 km', () {
      final data = fullReport();
      final points = temperaturePoints(data, data.today);
      expect(points.first.hour, 0);
      expect(points.last.hour, 24);
      expect(data.farthestView, 24000);
      expect(report().farthestView, 10000);
      expect(data.windGust, greaterThanOrEqualTo(data.windSpeed));
    });

    test('later days match the daily high and low', () {
      final data = fullReport();
      final day = data.days[5];
      final values = temperaturePoints(data, day).map((point) => point.value);
      expect(values.reduce((a, b) => a > b ? a : b), closeTo(day.max, 0.6));
      expect(values.reduce((a, b) => a < b ? a : b), closeTo(day.min, 0.6));
    });

    test('rain bars add up to the daily total', () {
      final wet = oneCall();
      final days = wet['daily'] as List;
      for (final day in days) {
        (day as Map)['rain'] = 6;
      }
      (days[5] as Map)
        ..remove('rain')
        ..['pop'] = 0.1;
      final data = WeatherReport.fromApi(wet, airJson, openMeteo());
      double bars(int index) => hoursOf(
        data,
        data.days[index],
      ).fold(0, (sum, hour) => sum + hour.rainMm);
      expect(bars(4), closeTo(6, 0.01));
      expect(bars(5), 0);
      final chances = hoursOf(
        data,
        data.days[5],
      ).map((hour) => hour.rainChance);
      expect(chances.every((chance) => chance <= 0.1), isTrue);
      expect(bars(8), closeTo(1.5, 0.01));
    });
  });

  test('a steady day shows a single number', () {
    final data = fullReport();
    MetricDay far(Metric metric) =>
        MetricDay(data, data.days[5], metric, units);
    expect(far(Metric.wind).headline.value, '14 km/h');
    expect(far(Metric.wind).summary, startsWith('Gió khoảng 14 km/h (cấp 3)'));
    expect(far(Metric.visibility).headline.value, '24 km');
    expect(
      far(Metric.visibility).summary,
      'Tầm nhìn cả ngày khoảng 24 km. Nhìn xa rất rõ.',
    );
    expect(far(Metric.humidity).summary, contains('Điểm sương khoảng 23°.'));
  });

  test('every metric of every day has a value and a note', () {
    for (final each in AppLanguage.values) {
      language = each;
      for (final data in [report(), fullReport()]) {
        for (final day in data.upcomingDays) {
          for (final metric in Metric.values) {
            final shown = MetricDay(data, day, metric, units);
            expect(shown.headline.value, isNotEmpty);
            expect(shown.ticks.length, greaterThan(1));
            expect(metric.about, isNotEmpty);
            if (shown.hasChart) {
              expect(shown.summary, isNotEmpty, reason: '$metric ${day.date}');
              expect(shown.at(12, shown.points.first.value).value, isNotEmpty);
            }
            shown.comparison;
          }
        }
      }
    }
    language = AppLanguage.vi;
  });

  test('chart ticks are round and cover every value', () {
    expect(niceTicks(23.4, 33.2, const [2, 4, 5]), [20, 24, 28, 32, 36]);
    final small = niceTicks(0, 0.3);
    expect(small.first, 0);
    expect(small.last, greaterThanOrEqualTo(0.3));
  });

  group('moon', () {
    test('full and new moons fall on the right days', () {
      expect(MoonState.at(DateTime.utc(2026, 12, 24, 1, 28)).phase, _near(0.5));
      final dark = MoonState.at(DateTime.utc(2026, 12, 9, 0, 52));
      expect(dark.lit, lessThan(0.005));
      expect(
        dark.nextFull
            .difference(DateTime.utc(2026, 12, 24, 1, 28))
            .inMinutes
            .abs(),
        lessThan(20),
      );
    });

    test('lunar calendar dates', () {
      expect(lunarDay(DateTime.utc(2026, 2, 17, 5)), 1);
      expect(lunarDay(DateTime.utc(2027, 2, 6, 5)), 1);
      expect(lunarDay(DateTime.utc(2026, 9, 25, 5)), 15);
      expect(lunarDay(fixedNow), 17);
      var before = lunarDay(DateTime.utc(2026, 1, 1, 5));
      for (var i = 1; i < 800; i++) {
        final day = lunarDay(DateTime.utc(2026, 1, 1 + i, 5));
        expect(day == before + 1 || (day == 1 && before >= 29), isTrue);
        before = day;
      }
    });
  });

  test('compared with past years', () {
    final climate = Climate.fromOpenMeteo(
      [for (final year in pastYears()) year as Map<String, dynamic>],
      {
        'daily': {'precipitation_sum': List.filled(30, 2)},
      },
      DateTime.utc(2026, 12, 25),
    );
    expect(climate.high, 30);
    expect(climate.low, 22);
    expect(climate.usualRain.last, closeTo(30, 0.001));
    expect(climate.rain.last, 60);
    expect(climate.hourHigh[14], closeTo(30, 0.001));
    final again = Climate.fromJson(climate.toJson());
    expect(again.rain, climate.rain);
  });

  group('forecast grid on the map', () {
    const area = GridArea(north: 20, south: 5, west: 175, east: 195);

    test('points past 180 degrees wrap to the right longitude', () {
      final points = area.points;
      expect(points, hasLength(165));
      expect(points.first.$1, closeTo(20, 0.001));
      expect(points.last.$1, closeTo(5, 0.001));
      expect(points.every((p) => p.$2 >= -180 && p.$2 < 180), isTrue);
      expect(points[10].$2, closeTo(-165, 0.001));
    });

    test('dry is transparent, heavy rain is coloured, edges fade', () {
      final grid = ForecastGrid.fromOpenMeteo(area, forecastGrid(165));
      final (dry, width, height) = drawGrid(grid, WeatherLayer.rain, 0);
      expect(dry.every((value) => value == 0), isTrue);
      final (wet, _, _) = drawGrid(grid, WeatherLayer.rain, 24);
      final middle = (height ~/ 2 * width + width ~/ 2) * 4;
      expect(wet[middle + 3], greaterThan(150));
      expect(wet[3], 0);
    });
  });

  test('data counts as stale after the device clock was changed', () {
    final data = report();
    expect(data.age, lessThan(const Duration(minutes: 1)));
    clock = () => data.fetchedAt.subtract(const Duration(hours: 4));
    expect(data.age, greaterThan(const Duration(days: 1)));
  });

  test('no moon is drawn on a rainy sky', () {
    clock = () => DateTime.utc(2026, 12, 25, 16);
    expect(SkyScene.of(report(), hcm).moonPhase, isNull);
    expect(
      SkyScene.of(report(oneCall(current: 800)), hcm).moonPhase,
      isNotNull,
    );
  });

  testWidgets('extra data gives 10 days and the additional cards', (
    tester,
  ) async {
    await openApp(
      tester,
      await testApp(user: twoCities, api: FakeOpenWeather(more: true)),
    );
    for (final label in const [
      'Dự báo 10 ngày',
      'So với mọi năm',
      '+3°',
      'Gió giật',
      'Phần sáng',
      'Mở trong Google Maps',
    ]) {
      await _show(tester, find.text(label));
    }
    expect(find.textContaining('OpenWeather và Open-Meteo'), findsOneWidget);
  });

  testWidgets('open the averages and switch to rainfall', (tester) async {
    await openApp(
      tester,
      await testApp(user: twoCities, api: FakeOpenWeather(more: true)),
    );
    await _open(tester, 'So với mọi năm');
    expect(find.textContaining('mức cao nhất trung bình là 30°'), findsOne);
    await tester.tap(find.text('Lượng mưa').last);
    await tester.pumpAndSettle();
    expect(find.text('60 mm'), findsOneWidget);
    expect(find.textContaining('nhiều hơn mọi năm 30 mm'), findsOneWidget);
  });

  testWidgets('averages that fail to load can be retried', (tester) async {
    final api = FakeOpenWeather();
    await openApp(tester, await testApp(user: twoCities, api: api));
    await _show(tester, find.text('Chưa tải được, bấm để thử lại.'));
    api.more = true;
    await tester.tap(find.text('Chưa tải được, bấm để thử lại.'));
    await tester.pumpAndSettle();
    expect(find.text('+3°'), findsOneWidget);
  });

  testWidgets('moon sheet: drag the ruler, tap a day, return to now', (
    tester,
  ) async {
    await openApp(tester, await testApp(user: twoCities));
    await _open(tester, 'Vừa qua rằm');
    final sheet = find.byType(MoonSheet);
    Finder inSheet(String text) =>
        find.descendant(of: sheet, matching: find.textContaining(text));
    expect(inSheet('25 tháng 12, 17:45'), findsOneWidget);
    await tester.drag(
      find.bySemanticsLabel('Thời điểm'),
      const Offset(-176, 0),
    );
    await tester.pumpAndSettle();
    expect(inSheet('25 tháng 12, 17:45'), findsNothing);
    await tester.tap(find.text('Về hiện tại'));
    await tester.pumpAndSettle();
    expect(inSheet('25 tháng 12, 17:45'), findsOneWidget);
    await _show(tester, find.byTooltip('Tháng sau'));
    await tester.tap(find.byTooltip('Tháng sau'));
    await tester.pumpAndSettle();
    expect(find.text('Tháng 1, 2027'), findsOneWidget);
    await _show(tester, find.descendant(of: sheet, matching: find.text('8')));
    await tester.tap(find.descendant(of: sheet, matching: find.text('8')));
    await tester.pumpAndSettle();
    await tester.drag(list.last, const Offset(0, 2000));
    await tester.pumpAndSettle();
    expect(inSheet('8 tháng 1, 17:45'), findsOneWidget);
  });

  testWidgets('change metric inside the detail sheet', (tester) async {
    await openApp(
      tester,
      await testApp(user: twoCities, api: FakeOpenWeather(more: true)),
    );
    await _open(tester, 'Độ ẩm');
    await tester.tap(find.byTooltip('Chọn loại số liệu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Áp suất').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('Áp suất trung bình 1.0'), findsOneWidget);
  });

  testWidgets('map: drag the time slider and press play', (tester) async {
    await openApp(
      tester,
      await testApp(user: twoCities, api: FakeOpenWeather(more: true)),
    );
    await tester.tap(find.byTooltip('Bản đồ'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('Bây giờ'), findsOneWidget);
    final track = find.bySemanticsLabel('Giờ trên bản đồ');
    await tester.drag(track, Offset(tester.getSize(track).width / 2, 0));
    await tester.pumpAndSettle();
    expect(find.textContaining('Ngày mai, '), findsOneWidget);
    await tester.tap(find.byTooltip('Phát dự báo'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    expect(find.byTooltip('Tạm dừng'), findsOneWidget);
    await tester.tap(find.byTooltip('Tạm dừng'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Phát dự báo'), findsOneWidget);
  });

  testWidgets('the map says when the forecast could not load', (tester) async {
    await openApp(tester, await testApp(user: twoCities));
    await tester.tap(find.byTooltip('Bản đồ'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.textContaining('Chưa tải được dự báo'), findsOneWidget);
  });

  testWidgets('animated: a page shrinks into its card and grows back', (
    tester,
  ) async {
    await openApp(
      tester,
      await testApp(user: twoCities, api: FakeOpenWeather(more: true)),
      motion: true,
    );
    final zoom = ProviderScope.containerOf(
      tester.element(find.byType(Scaffold).first),
    ).read(homeZoomProvider);
    Future<void> run(int milliseconds) async {
      for (var i = 0; i < milliseconds; i += 40) {
        await tester.pump(const Duration(milliseconds: 40));
      }
    }

    await tester.tap(find.byTooltip('Danh sách thành phố'));
    await run(200);
    expect(zoom.isMoving, isTrue);
    await run(1200);
    expect(zoom.isMoving, isFalse);
    await tester.tap(find.text('Hà Nội').last);
    await run(200);
    expect(zoom.isMoving, isTrue);
    await run(1200);
    expect(zoom.isMoving, isFalse);
    expect(find.byTooltip('Bản đồ'), findsOneWidget);
    expect(find.text('Hà Nội'), findsWidgets);
    await tester.pumpWidget(const SizedBox());
  });
}

Matcher _near(double value) => closeTo(value, 0.002);

Future<void> _show(WidgetTester tester, Finder finder) async {
  if (finder.evaluate().isEmpty) {
    await tester.scrollUntilVisible(finder, 200, scrollable: list.last);
  }
  await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);
  await tester.pumpAndSettle();
}

Future<void> _open(WidgetTester tester, String card) async {
  await _show(tester, find.text(card));
  await tester.tap(find.text(card));
  await tester.pumpAndSettle();
}
