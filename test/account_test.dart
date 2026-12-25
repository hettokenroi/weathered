import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:weather_app/src/data/cloud_data.dart';
import 'package:weather_app/src/data/user_data.dart';
import 'package:weather_app/src/state/account.dart';
import 'package:weather_app/src/state/providers.dart';

import 'helpers.dart';

const hue = Place(name: 'Huế', country: 'Việt Nam', lat: 16.46, lon: 107.6);
const son = 'son@example.com';

/// Một "máy" không có giao diện, chỉ chạy phần dữ liệu.
class Device {
  Device._(this.container, this.prefs);

  static Future<Device> start(
    FakeBackend firebase, {
    UserData user = const UserData(),
    SharedPreferences? prefs,
  }) async {
    if (prefs == null) {
      SharedPreferences.setMockInitialValues({
        'user_data': jsonEncode(user.toJson()),
      });
      SharedPreferences.resetStatic();
      prefs = await SharedPreferences.getInstance();
    }
    final container = ProviderContainer(
      overrides: [
        prefsProvider.overrideWithValue(prefs),
        backendProvider.overrideWith((ref) => firebase.backend),
        onlineProvider.overrideWith((ref) => const Stream.empty()),
      ],
    );
    addTearDown(container.dispose);
    container.listen(cloudSyncProvider, (_, _) {});
    await pumpEventQueue();
    return Device._(container, prefs);
  }

  final ProviderContainer container;
  final SharedPreferences prefs;

  UserData get user => container.read(userProvider);
  UserNotifier get edit => container.read(userProvider.notifier);
  List<String> get names => [for (final place in user.places) place.name];
}

void main() {
  late FakeBackend firebase;

  setUp(() => firebase = FakeBackend());

  test('dữ liệu lưu rồi đọc lại vẫn đúng thứ tự và đơn vị', () {
    const user = UserData(
      places: [hue, hanoi, hcm],
      settings: AppSettings(temp: TempUnit.fahrenheit, rainAlert: true),
    );
    final cloud = jsonDecode(jsonEncode(toCloud(user))) as CloudData;
    final read = withCloud(const UserData(useLocation: true), cloud);
    expect(read.places, user.places);
    expect(read.settings.temp, TempUnit.fahrenheit);
    // Vị trí và thông báo là của riêng từng máy.
    expect(read.useLocation, isTrue);
    expect(read.settings.rainAlert, isFalse);
    expect(cloudChanges(cloud, toCloud(user)), isEmpty);
  });

  test('mục hỏng trên máy chủ không làm mất các thành phố khác', () {
    final cloud = toCloud(const UserData(places: [hcm]));
    (cloud['places']! as Map)['hỏng'] = {'name': 'Không có toạ độ'};
    expect(withCloud(const UserData(), cloud).places, [hcm]);
    expect(withCloud(const UserData(), {'places': 'sai kiểu'}).places, isEmpty);
  });

  test('lần đầu đăng nhập thì gộp thành phố của máy với tài khoản', () async {
    await firebase.save(
      son,
      toCloud(
        const UserData(
          places: [hanoi],
          settings: AppSettings(wind: WindUnit.ms),
        ),
      ),
    );
    firebase.passwords[son] = 'matkhau';
    final phone = await Device.start(
      firebase,
      user: const UserData(places: [hcm]),
    );
    expect(phone.names, ['TP. Hồ Chí Minh']);

    await firebase.signInWithEmail(son, 'matkhau');
    await pumpEventQueue();
    expect(phone.names, ['Hà Nội', 'TP. Hồ Chí Minh']);
    expect(phone.user.settings.wind, WindUnit.ms);
    expect(withCloud(const UserData(), firebase.saved[son]!).places, [
      hanoi,
      hcm,
    ]);
  });

  test('sửa ở máy này thì máy kia thấy', () async {
    await firebase.createWithEmail(son, 'matkhau');
    final phone = await Device.start(
      firebase,
      user: const UserData(places: [hcm, hanoi]),
    );
    final tablet = await Device.start(firebase);
    expect(tablet.names, ['TP. Hồ Chí Minh', 'Hà Nội']);

    phone.edit.addPlace(hue);
    tablet.edit.setSettings(
      tablet.user.settings.copyWith(temp: TempUnit.fahrenheit),
    );
    await pumpEventQueue();
    expect(tablet.names, ['TP. Hồ Chí Minh', 'Hà Nội', 'Huế']);
    expect(phone.user.settings.temp, TempUnit.fahrenheit);

    tablet.edit.movePlace(2, 0);
    await pumpEventQueue();
    expect(phone.names, ['Huế', 'TP. Hồ Chí Minh', 'Hà Nội']);

    phone.edit.removePlace(hcm);
    await pumpEventQueue();
    expect(tablet.names, ['Huế', 'Hà Nội']);
  });

  test('mỗi lần sửa chỉ gửi phần thay đổi', () {
    final before = toCloud(const UserData(places: [hcm, hanoi]));
    final added = toCloud(const UserData(places: [hcm, hanoi, hue]));
    expect(cloudChanges(before, added).keys, ['places']);
    expect((cloudChanges(before, added)['places']! as Map).keys, [hue.key]);
    final removed = toCloud(const UserData(places: [hcm]));
    expect(cloudChanges(before, removed), {
      'places': {hanoi.key: null},
    });
  });

  test('mở lại app thì không trộn lại thành phố đã xoá ở máy khác', () async {
    await firebase.createWithEmail(son, 'matkhau');
    final phone = await Device.start(
      firebase,
      user: const UserData(places: [hcm, hanoi]),
    );
    phone.container.dispose();

    final cloud = firebase.saved[son]!;
    (cloud['places']! as Map).remove(hanoi.key);
    final again = await Device.start(firebase, prefs: phone.prefs);
    expect(again.names, ['TP. Hồ Chí Minh']);
  });

  test('đăng xuất thì giữ thành phố trên máy và ngừng gửi', () async {
    await firebase.createWithEmail(son, 'matkhau');
    final phone = await Device.start(
      firebase,
      user: const UserData(places: [hcm]),
    );
    await phone.container.read(accountActionsProvider).signOut();
    await pumpEventQueue();
    phone.edit.addPlace(hue);
    await pumpEventQueue();
    expect(phone.names, ['TP. Hồ Chí Minh', 'Huế']);
    expect((firebase.saved[son]!['places']! as Map).keys, [hcm.key]);
  });

  test('đổi sang tài khoản khác thì không trộn danh sách của nhau', () async {
    await firebase.save('google', toCloud(const UserData(places: [hue])));
    await firebase.createWithEmail(son, 'matkhau');
    final phone = await Device.start(
      firebase,
      user: const UserData(places: [hcm]),
    );
    await phone.container.read(accountActionsProvider).signOut();
    await firebase.signInWithGoogle();
    await pumpEventQueue();
    expect(phone.names, ['Huế']);
    expect((firebase.saved['google']!['places']! as Map).keys, [hue.key]);
  });

  test('mất mạng lúc đăng nhập thì giữ nguyên danh sách và báo lỗi', () async {
    await firebase.createWithEmail(son, 'matkhau');
    firebase.online = false;
    final phone = await Device.start(
      firebase,
      user: const UserData(places: [hcm]),
    );
    expect(phone.names, ['TP. Hồ Chí Minh']);
    expect(phone.container.read(syncFailedProvider), isTrue);
    expect(firebase.saved, isEmpty);
  });

  test('xoá tài khoản thì xoá cả dữ liệu trên máy chủ', () async {
    await firebase.createWithEmail(son, 'matkhau');
    final phone = await Device.start(
      firebase,
      user: const UserData(places: [hcm]),
    );
    expect(firebase.saved, isNotEmpty);
    final account = phone.container.read(accountProvider).requireValue!;
    final actions = phone.container.read(accountActionsProvider);
    await actions.delete(account, password: 'matkhau');
    await pumpEventQueue();
    expect(firebase.saved, isEmpty);
    expect(firebase.passwords, isEmpty);
    expect(phone.names, ['TP. Hồ Chí Minh']);
  });
}
