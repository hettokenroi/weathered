import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:weather_app/src/app.dart';
import 'package:weather_app/src/data/account.dart';
import 'package:weather_app/src/data/cloud_data.dart';
import 'package:weather_app/src/data/firebase_backend.dart';
import 'package:weather_app/src/data/location_service.dart';
import 'package:weather_app/src/data/notification_service.dart';
import 'package:weather_app/src/data/place_index.dart';
import 'package:weather_app/src/data/user_data.dart';
import 'package:weather_app/src/data/weather_models.dart';
import 'package:weather_app/src/state/account.dart';
import 'package:weather_app/src/state/providers.dart';
import 'package:weather_app/src/widgets/sticky_card.dart';
import 'package:weather_app/src/widgets/weather_map.dart';

const vietnam = 7 * 3600;

const hcm = Place(
  name: 'TP. Hồ Chí Minh',
  country: 'Việt Nam',
  lat: 10.78,
  lon: 106.7,
);
const hanoi = Place(
  name: 'Hà Nội',
  country: 'Việt Nam',
  lat: 21.04,
  lon: 105.85,
);

const twoCities = UserData(places: [hcm, hanoi]);

/// 17:45 ngày 25/12/2026 ở Việt Nam.
final fixedNow = DateTime.utc(2026, 12, 25, 10, 45);

int _seconds(DateTime vietnamTime) =>
    vietnamTime.millisecondsSinceEpoch ~/ 1000 - vietnam;

Map<String, dynamic> _weather(int id, {bool night = false}) => {
  'id': id,
  'main': '',
  'description': '',
  'icon': night ? '01n' : '01d',
};

/// Dữ liệu giống One Call 3.0: mưa đến 20 giờ rồi nhiều mây.
Map<String, dynamic> oneCall({
  double temp = 30,
  int current = 500,
  int Function(int index)? hourCondition,
  double Function(int index)? hourPop,
}) => {
  'lat': 10.78,
  'lon': 106.7,
  'timezone': 'Asia/Ho_Chi_Minh',
  'timezone_offset': vietnam,
  'current': {
    'dt': fixedNow.millisecondsSinceEpoch ~/ 1000,
    'temp': temp,
    'feels_like': temp + 5,
    'pressure': 1010,
    'humidity': 71,
    'dew_point': 24,
    'uvi': 0,
    'clouds': 80,
    'visibility': 10000,
    'wind_speed': 3.1,
    'wind_deg': 50,
    'weather': [_weather(current, night: true)],
  },
  'hourly': [
    for (var i = 0; i < 48; i++)
      {
        'dt': _seconds(DateTime.utc(2026, 12, 25, 17 + i)),
        'temp': 30 - (i % 12) * 0.5,
        'feels_like': 33 - (i % 12) * 0.5,
        'pressure': 1010,
        'humidity': 71,
        'dew_point': 24,
        'visibility': 10000,
        'wind_speed': 3.1,
        'wind_deg': 50,
        'uvi': (17 + i) % 24 == 12 ? 9.6 : 0,
        'pop': hourPop?.call(i) ?? (i < 4 ? 0.8 : 0.1),
        'weather': [_weather(hourCondition?.call(i) ?? (i < 4 ? 500 : 804))],
      },
  ],
  'daily': [
    for (var i = 0; i < 8; i++)
      {
        'dt': _seconds(DateTime.utc(2026, 12, 25 + i, 12)),
        'sunrise': _seconds(DateTime.utc(2026, 12, 25 + i, 6, 8)),
        'sunset': _seconds(DateTime.utc(2026, 12, 25 + i, 17, 37)),
        'moon_phase': 0.54,
        'temp': {
          'min': 24 + i % 3,
          'max': 33 + i % 2,
          'morn': 26,
          'day': 33,
          'eve': 30,
          'night': 27,
        },
        'feels_like': {'morn': 27, 'day': 37, 'eve': 33, 'night': 29},
        'pop': i == 0 ? 0.82 : 0.1,
        if (i == 0) 'rain': 1.1,
        'uvi': 9,
        'weather': [_weather(i == 0 ? 500 : 802)],
      },
  ],
};

const airJson = {
  'list': [
    {
      'main': {'aqi': 2},
      'components': {'pm2_5': 9.4},
    },
  ],
};

WeatherReport report([Map<String, dynamic>? data]) =>
    WeatherReport.fromApi(data ?? oneCall(), airJson);

/// Dự báo giống Open-Meteo: 10 ngày từng giờ, tính từ 0 giờ hôm qua.
Map<String, dynamic> openMeteo() {
  DateTime at(int i) => DateTime.utc(2026, 12, 24, i);
  List<num> hours(num Function(DateTime time, int i) value) => [
    for (var i = 0; i < 24 * 11; i++) value(at(i), i),
  ];
  // Nóng nhất lúc 14 giờ.
  double warm(DateTime time) => 28 + 5 * cos((time.hour - 14) / 12 * pi);
  return {
    'utc_offset_seconds': vietnam,
    'hourly': {
      'time': hours((time, _) => _seconds(time)),
      'temperature_2m': hours((time, _) => warm(time)),
      'apparent_temperature': hours((time, _) => warm(time) + 4),
      'relative_humidity_2m': hours((time, _) => 70),
      'dew_point_2m': hours((time, _) => 23),
      'precipitation_probability': hours((time, _) => 20),
      'precipitation': hours((time, _) => time.hour == 16 ? 1.5 : 0),
      'weather_code': hours((time, _) => time.hour == 16 ? 61 : 3),
      'pressure_msl': hours((time, i) => 1008 + i * 0.01),
      'visibility': hours((time, _) => 24000),
      'wind_speed_10m': hours((time, _) => 4),
      'wind_gusts_10m': hours((time, _) => 9),
      'wind_direction_10m': hours((time, _) => 315),
      'uv_index': hours((time, _) => time.hour == 12 ? 9 : 0),
      'is_day': hours((time, _) => time.hour > 5 && time.hour < 18 ? 1 : 0),
    },
    'daily': {
      'time': [for (var i = 0; i < 11; i++) _seconds(at(i * 24))],
      'weather_code': [for (var i = 0; i < 11; i++) 3],
      'temperature_2m_max': [for (var i = 0; i < 11; i++) 33],
      'temperature_2m_min': [for (var i = 0; i < 11; i++) 23],
      'precipitation_sum': [for (var i = 0; i < 11; i++) 1.5],
      'precipitation_probability_max': [for (var i = 0; i < 11; i++) 20],
      'uv_index_max': [for (var i = 0; i < 11; i++) 9],
      'sunrise': [for (var i = 0; i < 11; i++) _seconds(at(i * 24 + 6))],
      'sunset': [for (var i = 0; i < 11; i++) _seconds(at(i * 24 + 18))],
    },
  };
}

/// Mười năm trước, mỗi năm 37 ngày: cao nhất 30°, thấp nhất 22°, mưa 1 mm.
List<Object> pastYears() => [
  for (var year = 0; year < 10; year++)
    {
      'hourly': {
        'temperature_2m': [
          for (var i = 0; i < 37 * 24; i++)
            26 + 4 * cos((i % 24 - 14) / 12 * pi),
        ],
      },
      'daily': {
        'temperature_2m_max': List.filled(37, 30),
        'temperature_2m_min': List.filled(37, 22),
        'precipitation_sum': List.filled(37, 1),
      },
    },
];

/// Lưới dự báo cho bản đồ, mưa tăng dần theo giờ.
List<Object> forecastGrid(int points) => [
  for (var point = 0; point < points; point++)
    {
      'hourly': {
        'time': [for (var i = 0; i < 25; i++) _seconds(_hour(17 + i))],
        'precipitation': [for (var i = 0; i < 25; i++) i / 2],
        'temperature_2m': List.filled(25, 28),
        'wind_speed_10m': List.filled(25, 5),
        'cloud_cover': List.filled(25, 90),
      },
    },
];

DateTime _hour(int hour) => DateTime.utc(2026, 12, 25, hour);

/// OpenWeather giả. Đặt [online] là false để mô phỏng mất mạng, [more] là
/// true để có thêm số liệu của Open-Meteo.
class FakeOpenWeather {
  FakeOpenWeather({this.more = false});

  bool online = true;
  bool more;
  final requests = <String>[];

  late final client = MockClient((request) async {
    requests.add(request.url.path);
    if (!online) throw const SocketException('mất mạng');
    final query = request.url.queryParameters;
    final body = switch (request.url.path) {
      '/v1/archive' when more => pastYears(),
      '/v1/forecast' when more && query['latitude']!.contains(',') =>
        forecastGrid(query['latitude']!.split(',').length),
      '/v1/forecast' when more && !query.containsKey('hourly') => {
        'daily': {'precipitation_sum': List.filled(30, 2)},
      },
      '/v1/forecast' when more => openMeteo(),
      '/data/3.0/onecall' => oneCall(),
      '/data/2.5/air_pollution' => airJson,
      '/data/2.5/weather' => {
        'main': {'temp': 28},
      },
      '/geo/1.0/reverse' => [
        {
          'name': 'Ho Chi Minh City',
          'local_names': {'vi': 'Thành phố Hồ Chí Minh'},
          'lat': 10.78,
          'lon': 106.7,
          'country': 'VN',
        },
      ],
      // OpenWeather hay trả về một nơi nhiều lần với toạ độ hơi khác.
      '/geo/1.0/direct' => [
        for (final lat in const [15.9, 16.07, 16.4])
          {
            'name': 'Da Nang',
            'local_names': {'vi': 'Đà Nẵng'},
            'lat': lat,
            'lon': 108.2,
            'country': 'VN',
          },
      ],
      _ => const <Object>[],
    };
    return http.Response.bytes(utf8.encode(jsonEncode(body)), 200);
  });
}

class FakeLocation implements LocationService {
  const FakeLocation([this.problem]);
  final LocationProblem? problem;

  @override
  Future<(double, double)> locate({bool ask = true}) async {
    if (problem case final problem?) throw LocationFailure(problem);
    return (10.78, 106.7);
  }

  @override
  Future<void> openSettings(LocationProblem problem) async {}
}

class FakeNotifications extends NotificationService {
  List<PlannedNotice> planned = const [];

  @override
  bool get isSupported => true;

  @override
  Future<bool> requestPermission() async => true;

  @override
  Future<bool> canBeOnTime() async => false;

  @override
  Future<void> replaceAll(
    List<PlannedNotice> notices, {
    bool onTime = false,
  }) async => planned = notices;
}

/// Tài khoản và máy chủ giả. Nhiều "máy" dùng chung một [FakeBackend] để thử
/// đồng bộ.
class FakeBackend implements AccountService, CloudStore {
  final passwords = <String, String>{};
  final saved = <String, CloudData>{};
  final resets = <String>[];
  bool online = true;

  final _account = StreamController<Account?>.broadcast();
  final _edits = StreamController<String>.broadcast();
  Account? _current;

  Backend get backend => Backend(this, this);

  void _enter(Account? account) => _account.add(_current = account);

  @override
  Stream<Account?> get changes async* {
    yield _current;
    yield* _account.stream;
  }

  @override
  Future<bool> signInWithGoogle() async {
    _enter(const Account(uid: 'google', email: 'google@example.com'));
    return true;
  }

  @override
  Future<void> signInWithEmail(String email, String password) async {
    if (passwords[email] != password) {
      throw const AccountFailure(AccountProblem.wrongPassword);
    }
    _enter(Account(uid: email, email: email, hasPassword: true));
  }

  @override
  Future<void> createWithEmail(String email, String password) async {
    if (passwords.containsKey(email)) {
      throw const AccountFailure(AccountProblem.emailInUse);
    }
    passwords[email] = password;
    _enter(Account(uid: email, email: email, hasPassword: true));
  }

  @override
  Future<void> sendPasswordReset(String email) async => resets.add(email);

  @override
  Future<bool> confirmIdentity({String? password}) async {
    if (password != null && passwords[_current!.email] != password) {
      throw const AccountFailure(AccountProblem.wrongPassword);
    }
    return true;
  }

  @override
  Future<void> signOut() async => _enter(null);

  @override
  Future<void> delete([String? uid]) async {
    if (uid != null) {
      saved.remove(uid);
    } else {
      passwords.remove(_current!.email);
      _enter(null);
    }
  }

  @override
  Future<CloudData?> load(String uid) async {
    if (!online) throw const SocketException('mất mạng');
    return saved[uid];
  }

  @override
  Stream<CloudData> watch(String uid) async* {
    if (saved[uid] case final data?) yield data;
    yield* _edits.stream
        .where((edited) => edited == uid && saved[uid] != null)
        .map((_) => saved[uid]!);
  }

  /// Gộp giống Firestore: chỉ đụng tới các mục có trong [changes].
  @override
  Future<void> save(String uid, CloudData changes) async {
    final now = {...?saved[uid]};
    for (final MapEntry(:key, :value) in changes.entries) {
      now[key] = {...?(now[key] as Map?), ...(value! as Map)}
        ..removeWhere((_, value) => value == null);
    }
    // Đi qua JSON để giống dữ liệu nhận từ mạng.
    saved[uid] = jsonDecode(jsonEncode(now)) as CloudData;
    _edits.add(uid);
  }
}

class EmptyTiles extends TileProvider {
  static final _image = MemoryImage(
    base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9Q'
      'DwADhgGAWjR9awAAAABJRU5ErkJggg==',
    ),
  );

  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) =>
      _image;
}

final placeIndex = PlaceIndex.parse(
  File('assets/data/places.json').readAsStringSync(),
);

Future<Widget> testApp({
  UserData user = const UserData(),
  FakeOpenWeather? api,
  LocationService location = const FakeLocation(),
  FakeNotifications? notifications,
  FakeBackend? firebase,
}) async {
  SharedPreferences.setMockInitialValues({
    'user_data': jsonEncode(user.toJson()),
  });
  final prefs = await SharedPreferences.getInstance();
  return ProviderScope(
    overrides: [
      prefsProvider.overrideWithValue(prefs),
      httpClientProvider.overrideWithValue((api ?? FakeOpenWeather()).client),
      locationServiceProvider.overrideWithValue(location),
      notificationServiceProvider.overrideWithValue(
        notifications ?? FakeNotifications(),
      ),
      backendProvider.overrideWith((ref) => firebase?.backend),
      placeIndexProvider.overrideWith((ref) => placeIndex),
      onlineProvider.overrideWith((ref) => const Stream.empty()),
      tileProviderFactory.overrideWithValue(EmptyTiles.new),
    ],
    child: const WeatherApp(),
  );
}

/// Chữ bị cắt, bị bẻ đôi, lạc font hay đè lên nhau trên màn đang mở.
List<String> textProblems(WidgetTester tester) {
  final problems = <String>[];
  final inCards = <(String, Element, List<Rect>)>[];
  for (final element in find.byType(RichText).evaluate()) {
    final box = element.renderObject! as RenderParagraph;
    final text = box.text.toPlainText();
    if (text.isEmpty || !box.hasSize || box.size.isEmpty) continue;
    if (ModalRoute.of(element)?.isCurrent == false) continue;
    final font = box.text.style?.fontFamily ?? '';
    if (font != 'Inter' && !font.contains('Icons')) {
      problems.add('"$text" dùng font "$font"');
    }
    if (box.didExceedMaxLines) problems.add('"$text" bị cắt');
    if (box.maxLines != 1 &&
        box.getMinIntrinsicWidth(double.infinity) > box.size.width + 0.6) {
      problems.add('"$text" bị bẻ đôi');
    }
    final card = element.findAncestorWidgetOfExactType<StickyCard>();
    // Phần đầu của thẻ này ẩn sẵn sau nội dung, cuộn tới mới hiện.
    if (card == null || card.lateHeader) continue;
    final matrix = box.getTransformTo(null);
    final all = TextSelection(baseOffset: 0, extentOffset: text.length);
    inCards.add((
      text,
      element,
      [
        for (final part in box.getBoxesForSelection(all))
          MatrixUtils.transformRect(matrix, part.toRect().deflate(1.5)),
      ],
    ));
  }
  for (final (index, (text, element, parts)) in inCards.indexed) {
    final card = element.findAncestorWidgetOfExactType<StickyCard>();
    for (final (other, element, others) in inCards.skip(index + 1)) {
      if (element.findAncestorWidgetOfExactType<StickyCard>() != card) continue;
      final touching = parts.any(
        (a) => others.map(a.intersect).any((c) => c.width > 1 && c.height > 3),
      );
      if (touching) problems.add('"$text" đè lên "$other"');
    }
  }
  return problems;
}

Future<void> loadFonts() async {
  await initializeDateFormatting('vi');
  // Dùng font thật để kiểm tra chữ có tràn khung hay không.
  final loader = FontLoader('Inter');
  for (final weight in const [200, 300, 400, 500, 600, 700]) {
    loader.addFont(rootBundle.load('assets/fonts/Inter-$weight.ttf'));
  }
  await loader.load();
}

Future<void> openApp(
  WidgetTester tester,
  Widget app, {
  Size size = const Size(393, 852),
  double textScale = 1,
  bool motion = false,
}) async {
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  // Mưa rơi mãi nên phải tắt hiệu ứng thì pumpAndSettle mới dừng.
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      FakeAccessibilityFeatures(disableAnimations: !motion);
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  await tester.pumpWidget(app);
  if (!motion) return tester.pumpAndSettle().then((_) {});
  for (var i = 0; i < 30; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}
