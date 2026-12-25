import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:weather_app/src/data/cloud_data.dart';
import 'package:weather_app/src/data/location_service.dart';
import 'package:weather_app/src/data/user_data.dart';
import 'package:weather_app/src/data/weather_models.dart';
import 'package:weather_app/src/screens/settings_screen.dart';
import 'package:weather_app/src/state/providers.dart';

import 'helpers.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('vi');
    // Dùng font thật để kiểm tra chữ có tràn khung hay không.
    final loader = FontLoader('Inter');
    for (final weight in const [200, 300, 400, 500, 600, 700]) {
      loader.addFont(rootBundle.load('assets/fonts/Inter-$weight.ttf'));
    }
    await loader.load();
  });

  setUp(() => clock = () => fixedNow);

  Future<void> open(
    WidgetTester tester,
    Widget app, {
    Size size = const Size(393, 852),
    double textScale = 1,
  }) async {
    tester.view.physicalSize = size * 2;
    tester.view.devicePixelRatio = 2;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    // Mưa rơi mãi nên phải tắt hiệu ứng thì pumpAndSettle mới dừng.
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpWidget(app);
    await tester.pumpAndSettle();
  }

  const twoCities = UserData(places: [hcm, hanoi]);

  testWidgets('lần đầu mở: cho vị trí thì vào thẳng thời tiết', (tester) async {
    await open(tester, await testApp());
    expect(find.text('Xem thời tiết nơi bạn đang\u00A0ở'), findsOneWidget);
    await tester.tap(find.text('Dùng vị trí của tôi'));
    await tester.pumpAndSettle();
    expect(find.text('Vị trí của tôi'), findsOneWidget);
    expect(find.text('TP. Hồ Chí Minh'), findsWidgets);
    expect(find.text('C:33°  T:24°'), findsOneWidget);
  });

  testWidgets('không cho vị trí thì nói rõ và vẫn chọn được thành phố', (
    tester,
  ) async {
    await open(
      tester,
      await testApp(location: const FakeLocation(LocationProblem.denied)),
    );
    await tester.tap(find.text('Dùng vị trí của tôi'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('App chưa được phép xem vị trí'),
      findsOneWidget,
    );

    await tester.tap(find.text('Tự chọn thành phố'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'da lat');
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Đà Lạt'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Thêm'));
    await tester.pumpAndSettle();
    expect(find.text('Đà Lạt'), findsWidgets);
    expect(find.text('Thêm'), findsNothing);
    expect(find.byTooltip('Danh sách thành phố'), findsOneWidget);
  });

  testWidgets('cuộn xuống thì đầu trang thu gọn và thấy đủ các ô', (
    tester,
  ) async {
    await open(tester, await testApp(user: twoCities));
    for (final label in const [
      'Dự báo 8 ngày',
      'Chất lượng không khí',
      'Cảm nhận',
      'Gió',
      'Mặt trời mọc',
      'Tầm nhìn',
      'Vừa qua rằm',
      '1.010',
    ]) {
      await tester.scrollUntilVisible(
        find.text(label),
        200,
        scrollable: find.byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        ),
      );
    }
    await tester.pumpAndSettle();
    expect(find.text('30°  |  Mưa nhẹ'), findsOneWidget);
  });

  testWidgets('mất mạng thì giữ dữ liệu cũ, có mạng thì hết báo', (
    tester,
  ) async {
    final api = FakeOpenWeather();
    await open(tester, await testApp(user: twoCities, api: api));
    final container = ProviderScope.containerOf(
      tester.element(find.byType(Scaffold).first),
    );
    expect(container.read(weatherProvider(hcm)).value?.failure, isNull);
    api.online = false;
    await tester.drag(find.text('Dự báo 8 ngày'), const Offset(0, 190));
    await tester.pumpAndSettle();
    expect(find.textContaining('Không có mạng. Dữ liệu lúc'), findsOneWidget);
    expect(find.text('Dự báo 8 ngày'), findsOneWidget);

    api.online = true;
    await tester.tap(find.text('Thử lại'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Không có mạng'), findsNothing);
  });

  testWidgets('mất mạng ngay lần đầu thì hiện màn lỗi, thử lại được', (
    tester,
  ) async {
    final api = FakeOpenWeather()..online = false;
    await open(tester, await testApp(user: twoCities, api: api));
    expect(find.text('Chưa tải được thời tiết'), findsOneWidget);
    api.online = true;
    await tester.tap(find.text('Thử lại'));
    await tester.pumpAndSettle();
    expect(find.text('Dự báo 8 ngày'), findsOneWidget);
  });

  testWidgets('danh sách: mở thành phố, xoá rồi hoàn tác', (tester) async {
    await open(tester, await testApp(user: twoCities));
    await tester.tap(find.byTooltip('Danh sách thành phố'));
    await tester.pumpAndSettle();

    await tester.drag(find.text('Hà Nội'), const Offset(-380, 0));
    await tester.pumpAndSettle();
    expect(find.text('Đã xoá Hà Nội'), findsOneWidget);
    await tester.tap(find.text('Hoàn tác'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Hà Nội'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Bản đồ'), findsOneWidget);
    expect(find.text('Hà Nội'), findsWidgets);
  });

  testWidgets('đổi sang độ F thì mọi nơi đổi theo và vẫn còn sau khi lưu', (
    tester,
  ) async {
    await open(tester, await testApp(user: twoCities));
    await tester.tap(find.byTooltip('Danh sách thành phố'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Cài đặt'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('°C'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('°F'));
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(SettingsScreen)),
    );
    expect(
      container.read(userStoreProvider).read().settings.temp,
      TempUnit.fahrenheit,
    );
    await tester.tap(find.text('Xong'));
    await tester.pumpAndSettle();
    expect(find.text('86°'), findsWidgets);
  });

  testWidgets('kết quả tìm từ mạng không lặp lại nơi đã có', (tester) async {
    await open(tester, await testApp());
    await tester.tap(find.text('Tự chọn thành phố'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'da nang');
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('Đà Nẵng'), findsOneWidget);
  });

  testWidgets('bật báo mưa thì hẹn thông báo, tắt thì huỷ', (tester) async {
    final notifications = FakeNotifications();
    await open(
      tester,
      await testApp(user: twoCities, notifications: notifications),
    );
    await tester.tap(find.byTooltip('Danh sách thành phố'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Cài đặt'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Phiên bản'), 200);
    expect(find.text('Cho phép báo đúng giờ'), findsNothing);
    await tester.tap(find.text('Báo khi sắp mưa'));
    await tester.pumpAndSettle();
    expect(find.text('Cho phép báo đúng giờ'), findsOneWidget);
    await tester.tap(find.byType(Switch).last);
    await tester.pumpAndSettle();
    expect(notifications.planned, isNotEmpty);
    await tester.tap(find.byType(Switch).last);
    await tester.pumpAndSettle();
    expect(notifications.planned, isEmpty);
  });

  testWidgets('tạo tài khoản, xem tài khoản rồi xoá', (tester) async {
    final firebase = FakeBackend();
    await open(tester, await testApp(user: twoCities, firebase: firebase));
    await tester.tap(find.byTooltip('Danh sách thành phố'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Cài đặt'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Đăng nhập'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tiếp tục với email'));
    await tester.pumpAndSettle();

    final fields = find.byType(TextField);
    await tester.enterText(fields.first, 'son');
    await tester.enterText(fields.last, 'matkhau');
    await tester.tap(find.widgetWithText(FilledButton, 'Đăng nhập'));
    await tester.pumpAndSettle();
    expect(find.text('Email chưa đúng, bạn xem lại giúp.'), findsOneWidget);

    await tester.enterText(fields.first, 'son@example.com');
    await tester.tap(find.widgetWithText(FilledButton, 'Đăng nhập'));
    await tester.pumpAndSettle();
    expect(find.text('Email hoặc mật khẩu chưa đúng.'), findsOneWidget);

    await tester.tap(find.text('Quên mật khẩu?'));
    await tester.pumpAndSettle();
    expect(firebase.resets, ['son@example.com']);

    await tester.tap(find.text('Chưa có tài khoản? Tạo mới'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Tạo tài khoản'));
    await tester.pumpAndSettle();
    // Về lại màn Cài đặt, thẻ tài khoản đã có email.
    expect(find.text('son@example.com'), findsOneWidget);
    expect(find.text('Đang đồng bộ'), findsOneWidget);
    expect(firebase.saved.keys, ['son@example.com']);

    await tester.tap(find.text('son@example.com'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xoá tài khoản'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'sai');
    await tester.tap(find.text('Xoá'));
    await tester.pumpAndSettle();
    expect(find.text('Mật khẩu chưa đúng.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'matkhau');
    await tester.tap(find.text('Xoá'));
    await tester.pumpAndSettle();
    expect(firebase.saved, isEmpty);
    expect(find.text('Đăng nhập'), findsOneWidget);
  });

  testWidgets('máy mới đăng nhập từ màn đầu thì thấy thành phố đã lưu', (
    tester,
  ) async {
    final firebase = FakeBackend();
    await firebase.save('google', toCloud(twoCities));
    await open(tester, await testApp(firebase: firebase));
    await tester.tap(find.text('Đã có tài khoản? Đăng nhập'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tiếp tục với Google'));
    await tester.pumpAndSettle();
    expect(find.text(twoCities.places.first.name), findsWidgets);
    expect(find.byTooltip('Danh sách thành phố'), findsOneWidget);
  });

  testWidgets('đăng nhập ở màn đầu không làm hai nút xê dịch', (tester) async {
    await open(tester, await testApp(firebase: FakeBackend()));
    final button = find.text('Tự chọn thành phố');
    final before = tester.getCenter(button);
    await tester.tap(find.text('Đã có tài khoản? Đăng nhập'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tiếp tục với Google'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Đã đăng nhập: '), findsOneWidget);
    expect(tester.getCenter(button), before);
  });

  testWidgets('chi tiết nhiệt độ và UV đổi được ngày', (tester) async {
    await open(tester, await testApp(user: twoCities));
    await tester.tap(find.textContaining('Mưa nhẹ đến 21 giờ'));
    await tester.pumpAndSettle();
    expect(find.text('Thứ Sáu, 25 tháng 12'), findsOneWidget);
    await tester.tap(find.text('28'));
    await tester.pumpAndSettle();
    expect(find.text('Thứ Hai, 28 tháng 12'), findsOneWidget);
    expect(find.textContaining('chưa có dự báo từng giờ'), findsOneWidget);
    await tester.tap(find.text('Cảm nhận'));
    await tester.pumpAndSettle();
    expect(find.text('37°'), findsOneWidget);
  });

  testWidgets('bản đồ đổi được lớp và có nhiệt độ các nơi', (tester) async {
    await open(tester, await testApp(user: twoCities));
    await tester.tap(find.byTooltip('Bản đồ'));
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(find.text('Rất lớn'), findsOneWidget);
    expect(find.text('28°'), findsWidgets);
    // Thư viện bản đồ mặc định vẽ lưới ô vuông lên mặt biển.
    expect(find.byType(PlaceholderGridLayer), findsNothing);
    await tester.tap(find.text('Mây'));
    await tester.pumpAndSettle();
    expect(find.text('Kín trời'), findsOneWidget);
    // Bỏ app để đồng hồ giữ nhiệt độ 10 phút dừng theo.
    await tester.pumpWidget(const SizedBox());
  });

  // Tràn khung làm test tự báo lỗi, nên chỉ cần mở qua các màn.
  for (final (name, size, scale) in const [
    ('máy nhỏ, chữ to', Size(320, 640), 1.3),
    ('máy rộng', Size(1280, 800), 1.0),
  ]) {
    testWidgets('không tràn khung trên $name', (tester) async {
      await open(
        tester,
        await testApp(user: twoCities),
        size: size,
        textScale: scale,
      );
      final list = find.byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
      );
      for (var i = 0; i < 12; i++) {
        await tester.drag(list, const Offset(0, -300));
        await tester.pump();
      }
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Danh sách thành phố'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Cài đặt'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Đăng nhập'));
      await tester.pumpAndSettle();
      expect(find.text('Tiếp tục với Google'), findsOneWidget);
      await tester.tap(find.text('Tiếp tục với Google'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Bản này chưa mở đăng nhập'), findsOneWidget);
    });
  }
}
