import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:weather_app/src/data/notification_service.dart';
import 'package:weather_app/src/data/user_data.dart';
import 'package:weather_app/src/data/vietnam.dart';
import 'package:weather_app/src/data/weather_models.dart';
import 'package:weather_app/src/utils/weather_text.dart';

import 'helpers.dart';

void main() {
  const units = Units(AppSettings());

  setUpAll(() => initializeDateFormatting('vi'));
  setUp(() => clock = () => fixedNow);

  test('giờ lấy theo nơi xem, không theo máy', () {
    expect(report().now, DateTime.utc(2026, 12, 25, 17, 45));
    expect(report().hours.first.time.hour, 17);
    expect(report().today.date, DateTime.utc(2026, 12, 25));
  });

  group('câu tóm tắt', () {
    test('mưa rồi tạnh', () {
      expect(summary(report(), units), 'Mưa nhẹ đến 21 giờ, sau đó nhiều mây.');
    });

    test('không báo thay đổi chỉ kéo dài một giờ', () {
      final data = oneCall(
        current: 804,
        hourCondition: (i) => i == 3 ? 800 : 804,
        hourPop: (_) => 0,
      );
      expect(
        summary(report(data), units),
        startsWith('Nhiều mây suốt 24 giờ tới.'),
      );
    });

    test('đang nắng mà lát nữa mưa', () {
      final data = oneCall(
        current: 800,
        hourCondition: (i) => i >= 10 ? 501 : 800,
        hourPop: (_) => 0.6,
      );
      expect(
        summary(report(data), units),
        'Trời quang đến 3 giờ sáng mai, sau đó mưa vừa.',
      );
    });
  });

  test('đổi đơn vị và viết số kiểu Việt Nam', () {
    const other = Units(
      AppSettings(
        temp: TempUnit.fahrenheit,
        wind: WindUnit.ms,
        pressure: PressureUnit.mmhg,
        rain: RainUnit.inch,
      ),
    );
    expect(units.temp(29.6), '30°');
    expect(units.temp(-0.2), '0°');
    expect(units.wind(3.1), '11 km/h');
    expect(units.pressureValue(1010), '1.010');
    expect(units.rain(1.1), '1,1 mm');
    expect(other.temp(30), '86°');
    expect(other.wind(3.1), '3 m/s');
    expect(other.pressureValue(1010), '758');
    expect(other.rain(25.4), '1 inch');
  });

  test('hướng gió, cấp gió, mức UV, pha trăng', () {
    expect([0, 50, 200, 350].map((d) => windDirection(d.toDouble())), [
      'Bắc',
      'Đông Bắc',
      'Nam',
      'Bắc',
    ]);
    expect([0.0, 3.1, 40.0].map(windForce), [0, 2, 12]);
    expect([2.4, 5.0, 9.0, 11.0].map(uvLevel), [
      'Thấp',
      'Trung bình',
      'Rất cao',
      'Cực cao',
    ]);
    expect([0.0, 0.5, 0.54, 0.99].map(moonName), [
      'Trăng non',
      'Trăng tròn',
      'Vừa qua rằm',
      'Trăng non',
    ]);
  });

  group('biểu đồ trong ngày', () {
    test('hôm nay ghép giờ đã qua từ các mốc sáng, trưa', () {
      final data = report();
      final points = temperaturePoints(data, data.today);
      expect(points.map((point) => point.hour).take(3), [6, 12, 17]);
      expect(points.last.hour, 23);
    });

    test('ngày xa chỉ có các mốc trong ngày', () {
      final data = report();
      final points = temperaturePoints(data, data.days[5]);
      expect(points.map((point) => point.hour), [0, 6, 12, 15, 18, 24]);
      expect(points[3].value, data.days[5].max);
      expect(dayNote(data, data.days[5], units), startsWith('Cao nhất 34°'));
    });

    test('ngày mai có đủ từng giờ thì nói giờ nóng nhất', () {
      final data = report();
      expect(
        dayNote(data, data.days[1], units),
        startsWith('Nóng nhất khoảng'),
      );
    });

    test('UV ước tính không vượt mức cao nhất của ngày', () {
      final data = report();
      final uv = uvPoints(data, data.days[5]);
      expect(uv.estimated, isTrue);
      expect(uv.points, hasLength(24));
      expect(
        uv.points.map((point) => point.value).reduce((a, b) => a > b ? a : b),
        inInclusiveRange(8.5, 9),
      );
      expect(uv.points.first.value, 0);
    });
  });

  group('thông báo', () {
    test('báo trước khi mưa 30 phút, một lần mỗi đợt', () {
      final data = oneCall(
        current: 804,
        hourCondition: (i) => i >= 6 && i < 9 ? 500 : 804,
        hourPop: (_) => 0.7,
      );
      final notices = planNotices(
        report(data),
        hcm,
        const AppSettings(rainAlert: true),
      );
      expect(notices, hasLength(1));
      // Mưa lúc 23 giờ Việt Nam, tức 16:00 UTC.
      expect(notices.single.at.toUtc(), DateTime.utc(2026, 12, 25, 15, 30));
      expect(notices.single.title, 'Sắp mưa ở TP. Hồ Chí Minh');

      // Máy có thể báo trễ thì hẹn sớm 1 tiếng.
      final early = planNotices(
        report(data),
        hcm,
        const AppSettings(rainAlert: true),
        onTime: false,
      );
      expect(early.single.at.toUtc(), DateTime.utc(2026, 12, 25, 15));
    });

    test('tắt hết thì không hẹn gì', () {
      expect(planNotices(report(), hcm, const AppSettings()), isEmpty);
    });

    test('mỗi sáng một tin, bỏ các giờ đã qua', () {
      final notices = planNotices(
        report(),
        hcm,
        const AppSettings(morningForecast: true),
      );
      expect(notices, isNotEmpty);
      expect(notices.every((notice) => notice.at.isAfter(fixedNow)), isTrue);
      expect(notices.map((notice) => notice.id).toSet().length, notices.length);
    });
  });

  group('tìm thành phố có sẵn', () {
    test('gõ không dấu, ưu tiên Việt Nam', () {
      expect(placeIndex.search('da').map((p) => p.name).take(2), [
        'Đà Nẵng',
        'Đà Lạt',
      ]);
      expect(placeIndex.search('sai gon').first.name, 'TP. Hồ Chí Minh');
      expect(placeIndex.search('Hội An').single.subtitle, 'Đà Nẵng, Việt Nam');
      expect(placeIndex.search('beijing').first.name, 'Bắc Kinh');
      expect(placeIndex.search('  '), isEmpty);
    });

    test('rút gọn tên và đổi tỉnh cũ sang tỉnh mới', () {
      expect(shortPlaceName('Thành phố Đà Lạt'), 'Đà Lạt');
      expect(shortPlaceName('Thành phố Hồ Chí Minh'), 'TP. Hồ Chí Minh');
      expect(regionName('Bình Thuận Province', 'VN'), 'Lâm Đồng');
      expect(regionName('Upper Austria', 'AT'), 'Upper Austria');
    });
  });

  test('dữ liệu người dùng lưu rồi đọc lại vẫn đủ', () {
    const user = UserData(
      places: [hcm, hanoi],
      recent: [hanoi],
      useLocation: true,
      settings: AppSettings(temp: TempUnit.fahrenheit, morningMinutes: 420),
    );
    final copy = UserData.fromJson(user.toJson());
    expect(copy.places, user.places);
    expect(copy.useLocation, isTrue);
    expect(copy.settings.temp, TempUnit.fahrenheit);
    expect(copy.settings.morningMinutes, 420);
  });
}
