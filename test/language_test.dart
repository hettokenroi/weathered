import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:weather_app/src/data/account.dart';
import 'package:weather_app/src/data/cloud_data.dart';
import 'package:weather_app/src/data/location_service.dart';
import 'package:weather_app/src/data/notification_service.dart';
import 'package:weather_app/src/data/user_data.dart';
import 'package:weather_app/src/data/vietnam.dart';
import 'package:weather_app/src/data/weather_models.dart';
import 'package:weather_app/src/screens/settings_screen.dart';
import 'package:weather_app/src/state/providers.dart';
import 'package:weather_app/src/utils/language.dart';
import 'package:weather_app/src/utils/weather_text.dart';

import 'helpers.dart';

const english = AppSettings(language: AppLanguage.en);
const englishUser = UserData(places: [hcm, hanoi], settings: english);

/// Chữ cái chỉ có trong tiếng Việt, và vài chữ của app không có dấu.
final _vietnamese = RegExp(
  '[ạảấầẩẫậắằẳẵặẹẻẽếềểễệỉịọỏốồổỗộớờởỡợụủứừửữựỳỵỷỹđơưăâêôàáãèéìíòóõùúýĐÁÂ]|'
  r'\b(Xong|Cao|Trang|Nam|Cho|Kinh)\b',
);

/// Mọi chữ trên màn hình, kể cả chữ dành cho trình đọc màn hình.
Set<String> _allText(WidgetTester tester) {
  final found = <String>{};
  for (final widget in tester.allWidgets) {
    switch (widget) {
      case RichText(:final text):
        found.add(text.toPlainText(includeSemanticsLabels: false));
      case Tooltip(:final message?):
        found.add(message);
      case Semantics(:final properties):
        found.addAll([?properties.label, ?properties.value, ?properties.hint]);
        for (final action
            in properties.customSemanticsActions?.keys ??
                const <CustomSemanticsAction>[]) {
          found.add(action.label ?? '');
        }
      case Text(:final semanticsLabel?):
        found.add(semanticsLabel);
    }
  }
  return found;
}

final list = find.byWidgetPredicate(
  (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
);

void main() {
  setUpAll(loadFonts);
  setUp(() => clock = () => fixedNow);
  tearDown(() => language = AppLanguage.vi);

  for (final (name, size, scale) in const [
    ('máy thường', Size(393, 852), 1.0),
    ('máy nhỏ, chữ to', Size(320, 640), 1.3),
  ]) {
    testWidgets('tiếng Anh: không màn nào sót tiếng Việt ($name)', (
      tester,
    ) async {
      final Sweeper(:check, :tap, :sweep, :seen) = Sweeper(tester);
      final firebase = FakeBackend();
      final api = FakeOpenWeather();
      await openApp(
        tester,
        await testApp(
          user: englishUser,
          firebase: firebase,
          api: api,
          notifications: FakeNotifications(),
        ),
        size: size,
        textScale: scale,
      );
      await sweep('màn chính');

      await tap(find.textContaining('Light rain until 21:00'));
      await sweep('chi tiết nhiệt độ');
      await tap(find.text('28'));
      check('chi tiết ngày xa');
      await tap(find.byTooltip('Close'));

      await tap(find.text('UV index'));
      await sweep('chi tiết UV');
      await tap(find.byTooltip('Close'));

      await tap(find.byTooltip('Map'));
      for (final layer in const ['Temp', 'Wind', 'Clouds', 'Rain']) {
        await tap(find.text(layer));
        check('bản đồ $layer');
      }
      await tap(find.text('Done'));

      await tap(find.byTooltip('City list'));
      check('danh sách');
      await tester.drag(find.text('Hanoi').last, const Offset(-380, 0));
      await tester.pumpAndSettle();
      check('vừa xoá');
      await tap(find.text('Undo'));

      await tap(find.text('Search for a city'));
      await tester.enterText(find.byType(TextField), 'da nang');
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      check('tìm kiếm');
      await tap(find.text('Da Nang'));
      check('xem thử');
      await tap(find.text('Cancel'));
      await tester.enterText(find.byType(TextField), 'qwertyuiop');
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      check('tìm không thấy');
      await tester.enterText(find.byType(TextField), '');
      await tester.pumpAndSettle();
      check('tìm gần đây');
      await tap(find.text('Cancel'));

      await tap(find.byTooltip('Settings'));
      await tap(find.text('Rain alerts'));
      await sweep('cài đặt');
      await tap(find.textContaining('tap to change'));
      check('chọn giờ');
      await tap(find.text('Cancel'));
      await tester.drag(list.last, const Offset(0, 3000));
      await tester.pumpAndSettle();

      await tap(find.text('Sign in'));
      check('đăng nhập');
      await tap(find.text('Continue with email'));
      check('đăng nhập bằng email');
      final fields = find.byType(TextField);
      await tester.enterText(fields.first, 'son@example.com');
      await tester.enterText(fields.last, 'matkhau');
      await tap(find.widgetWithText(FilledButton, 'Sign in'));
      check('sai mật khẩu');
      await tap(find.text('No account? Create one'));
      check('tạo tài khoản');
      await tap(find.widgetWithText(FilledButton, 'Create account'));
      check('cài đặt khi đã đăng nhập');
      await tap(find.text('son@example.com'));
      check('tài khoản');
      await tap(find.text('Delete account'));
      check('hỏi xoá tài khoản');
      await tap(find.text('Delete'));
      check('thiếu mật khẩu');
      expect(seen.length, greaterThan(150));
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('tiếng Anh: các bảng số liệu ($name)', (tester) async {
      final Sweeper(:check, :tap, :sweep, seen: _) = Sweeper(tester);
      await openApp(
        tester,
        await testApp(user: englishUser, api: FakeOpenWeather(more: true)),
        size: size,
        textScale: scale,
      );
      await sweep('màn chính đủ số liệu');
      for (final tile in const [
        'Feels like',
        'Wind',
        'UV index',
        'Precipitation',
        'Visibility',
        'Humidity',
        'Pressure',
      ]) {
        await tap(find.text(tile));
        await sweep(tile);
        await tap(find.text('30'));
        await sweep('$tile ngày xa');
        await tap(find.byTooltip('Choose what to show'));
        check('$tile, chọn loại');
        await tester.tapAt(const Offset(5, 5));
        await tester.pumpAndSettle();
        await tap(find.byTooltip('Close'));
      }
      // Đang ở cuối trang, thẻ này nằm phía trên.
      await tester.drag(list.last, const Offset(0, 9000));
      await tester.pumpAndSettle();
      await tap(find.text('Averages'));
      check('so với mọi năm');
      await tap(find.text('Precipitation').last);
      // Bảng này ngắn, kéo xuống ở đầu trang là đóng luôn.
      await sweep('mưa so với mọi năm', back: false);
      await tap(find.byTooltip('Close'));
      await tap(find.text('Next full moon'));
      await sweep('mặt trăng');
      await tap(find.byTooltip('Close'));
      await tap(find.byTooltip('Map'));
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      check('bản đồ có giờ');
      await tester.tap(find.byTooltip('Play the forecast'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      check('bản đồ đang phát');
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('tiếng Anh: màn đầu, màn lỗi và dữ liệu cũ', (tester) async {
    final api = FakeOpenWeather()..online = false;
    await openApp(
      tester,
      await testApp(
        user: const UserData(settings: english),
        api: api,
        location: const FakeLocation(LocationProblem.denied),
      ),
    );
    await tester.tap(find.text('Use my location'));
    await tester.pumpAndSettle();
    expect(find.textContaining('isn’t allowed'), findsOneWidget);
    expect(_allText(tester).where(_vietnamese.hasMatch), isEmpty);

    final container = ProviderScope.containerOf(
      tester.element(find.byType(Scaffold)),
    );
    container.read(userProvider.notifier).addPlace(hanoi);
    await tester.pumpAndSettle();
    expect(find.text('Couldn’t load the weather'), findsOneWidget);
    expect(_allText(tester).where(_vietnamese.hasMatch), isEmpty);

    api.online = true;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    api.online = false;
    await tester.drag(find.text('8-day forecast'), const Offset(0, 190));
    await tester.pumpAndSettle();
    expect(find.text('You’re offline. Data from 17:45.'), findsOneWidget);
    expect(_allText(tester).where(_vietnamese.hasMatch), isEmpty);
  });

  testWidgets('đổi tiếng ở màn đầu', (tester) async {
    await openApp(tester, await testApp());
    await tester.tap(find.text('ENG'));
    await tester.pumpAndSettle();
    expect(find.text('Choose a city'), findsOneWidget);
    expect(_allText(tester).where(_vietnamese.hasMatch), isEmpty);
    await tester.tap(find.text('VIE'));
    await tester.pumpAndSettle();
    expect(find.text('Tự chọn thành phố'), findsOneWidget);
  });

  testWidgets('đổi tiếng trong Cài đặt: đổi hết, vẫn ở Cài đặt, nhớ lần sau', (
    tester,
  ) async {
    final firebase = FakeBackend();
    final notifications = FakeNotifications();
    await openApp(
      tester,
      await testApp(
        user: const UserData(
          places: [hcm, hanoi],
          settings: AppSettings(morningForecast: true),
        ),
        firebase: firebase,
        notifications: notifications,
      ),
    );
    expect(notifications.planned.first.title, contains('Thời tiết TP.'));
    await tester.tap(find.byTooltip('Danh sách thành phố'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Cài đặt'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ngôn ngữ'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();

    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(find.text('Language and units'), findsOneWidget);
    expect(notifications.planned.first.title, 'Today in Ho Chi Minh City');
    // Màn nằm phía dưới cũng đổi theo, không cần mở lại app.
    expect(_allText(tester).where(_vietnamese.hasMatch), isEmpty);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('Hanoi'), findsWidgets);
    expect(_allText(tester).where(_vietnamese.hasMatch), isEmpty);

    final container = ProviderScope.containerOf(
      tester.element(find.byType(Scaffold).first),
    );
    final saved = container.read(userStoreProvider).read();
    expect(saved.settings.language, AppLanguage.en);
    // Tên lưu trong máy và tài khoản vẫn là tiếng Việt như cũ.
    expect(saved.places, [hcm, hanoi]);
    expect(saved.places.last.name, 'Hà Nội');
    expect(toCloud(saved)['units'], isNot(contains('language')));
  });

  test('tài khoản không làm đổi tiếng của máy', () {
    final joined = withCloud(englishUser, toCloud(twoCities));
    expect(joined.settings.language, AppLanguage.en);
  });

  test('chưa chọn thì là tiếng Việt', () {
    expect(AppSettings.fromJson(const {}).language, AppLanguage.vi);
  });

  group('tên nơi bằng tiếng Anh', () {
    setUp(() => language = AppLanguage.en);

    test('Việt Nam', () {
      expect(plainPlaceName('Đà Nẵng'), 'Da Nang');
      expect(plainPlaceName('Đắk Lắk'), 'Dak Lak');
      expect(plainPlaceName('Quận 1'), 'District 1');
      expect(plainPlaceName('Quận Ba Đình'), 'Ba Dinh District');
      expect(hcm.label, 'Ho Chi Minh City');
      expect(hanoi.label, 'Hanoi');
      final hoiAn = placeIndex.search('Hoi An').single;
      expect(hoiAn.label, 'Hoi An');
      expect(hoiAn.subtitle, 'Da Nang, Vietnam');
    });

    test('gõ tên tiếng Anh thì tìm thấy', () {
      for (final (query, label, country) in const [
        ('hanoi', 'Hanoi', 'Vietnam'),
        ('ho chi minh city', 'Ho Chi Minh City', 'Vietnam'),
        ('saigon', 'Ho Chi Minh City', 'Vietnam'),
        ('london', 'London', 'United Kingdom'),
        ('shanghai', 'Shanghai', 'China'),
        ('vienna', 'Vienna', 'Austria'),
        ('copenhagen', 'Copenhagen', 'Denmark'),
        ('hong kong', 'Hong Kong', 'Hong Kong'),
        ('tokyo', 'Tokyo', 'Japan'),
      ]) {
        final found = placeIndex.search(query).first;
        expect((found.label, found.subtitle), (label, country), reason: query);
      }
    });

    test('mọi nơi có sẵn đều có tên tiếng Anh', () {
      final onlyVietnamese = RegExp(
        '[ạảấầẩẫậắằẳẵặẹẻẽếềểễệỉịọỏốồổỗộớờởỡợụủứừửữựỳỵỷỹđơưĐƠƯ]|'
        r'\b(Trạm|Sông|Đảo|Thành|Quận)\b',
      );
      final left = [
        for (final place in placeIndex.places)
          for (final text in [place.label, place.subtitle])
            if (onlyVietnamese.hasMatch(text)) text,
      ];
      expect(left, isEmpty);
    });

    test('nơi tìm từ mạng giữ tên tiếng Anh sau khi lưu', () {
      const place = Place(
        name: 'Luân Đôn',
        english: 'London',
        region: 'Ontario',
        country: 'Canada',
        lat: 42.98,
        lon: -81.24,
      );
      final copy = Place.fromJson(place.toJson());
      expect('${copy.label}, ${copy.subtitle}', 'London, Ontario, Canada');
      expect(hanoi.toJson(), isNot(contains('english')));
    });
  });

  test('câu, ngày giờ và con số viết theo tiếng Anh', () {
    language = AppLanguage.en;
    const units = Units(english);
    final data = report();
    final monday = data.days.firstWhere((day) => day.date.weekday == 1);
    expect(units.rain(1234.5), '1,234.5 mm');
    expect(units.pressureValue(1010), '1,010');
    expect(longDate(data.now), 'Friday, December 25');
    expect(shortWeekday(monday.date), 'Mon');
    expect(dayName(data.now, data.now), 'Today');
    expect(dayName(monday.date, data.now), 'Mon');
    expect(hourText(8), '08:00');
    expect(summary(data, units), 'Light rain until 21:00, then cloudy.');
    expect(windDirection(45), 'Northeast');
    expect(moonName(0.55), 'Waning gibbous');
    expect(AccountProblem.offline.message, startsWith('You’re offline'));

    final notice = planNotices(
      report(
        oneCall(
          current: 804,
          hourCondition: (i) => i >= 6 && i < 9 ? 500 : 804,
          hourPop: (_) => 0.7,
        ),
      ),
      hcm,
      english.copyWith(rainAlert: true),
    ).single;
    expect(notice.title, 'Rain soon in Ho Chi Minh City');
    expect(notice.body, 'Light rain from around 23:00, 70% chance.');
  });
}

/// Mở, cuộn từng màn và soi mọi chữ đang hiện.
class Sweeper {
  Sweeper(this.tester);
  final WidgetTester tester;
  final seen = <String>{};

  void check(String screen) {
    final all = _allText(tester);
    seen.addAll(all);
    expect(
      all.where((text) => text != 'Tiếng Việt').where(_vietnamese.hasMatch),
      isEmpty,
      reason: screen,
    );
  }

  Future<void> tap(Finder finder) async {
    if (finder.evaluate().isEmpty) {
      await tester.scrollUntilVisible(finder, 200, scrollable: list.last);
    }
    // Có chữ xuất hiện nhiều lần trên màn hình, lấy chỗ đầu tiên.
    expect(finder, findsWidgets);
    final target = finder.first;
    await Scrollable.ensureVisible(tester.element(target), alignment: 0.5);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Future<void> sweep(String screen, {bool back = true}) async {
    check(screen);
    for (var i = 0; i < 12; i++) {
      await tester.drag(list.last, const Offset(0, -300));
      await tester.pump();
      check(screen);
    }
    await tester.pumpAndSettle();
    if (!back) return;
    await tester.drag(list.last, const Offset(0, 9000));
    await tester.pumpAndSettle();
  }
}
