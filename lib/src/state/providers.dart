import 'dart:async';
import 'dart:convert';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../data/location_service.dart';
import '../data/notification_service.dart';
import '../data/open_meteo.dart';
import '../data/place_index.dart';
import '../data/user_data.dart';
import '../data/vietnam.dart';
import '../data/weather_api.dart';
import '../data/weather_models.dart';
import '../utils/language.dart';
import '../utils/weather_text.dart';

/// Dự báo mới hơn mức này thì không tải lại.
const freshFor = Duration(minutes: 10);

/// Được gán trong main() trước khi app chạy.
final prefsProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError(),
);

final httpClientProvider = Provider<http.Client>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return client;
});

final weatherApiProvider = Provider(
  (ref) => WeatherApi(ref.watch(httpClientProvider)),
);
final weatherCacheProvider = Provider(
  (ref) => WeatherCache(ref.watch(prefsProvider)),
);
final locationServiceProvider = Provider(
  (ref) => LocationService(ref.watch(prefsProvider)),
);
final notificationServiceProvider = Provider((ref) => NotificationService());
final placeIndexProvider = FutureProvider((ref) => PlaceIndex.load());

/// true khi máy có mạng.
final onlineProvider = StreamProvider<bool>(
  (ref) => Connectivity().onConnectivityChanged.map(
    (results) => results.any((result) => result != ConnectivityResult.none),
  ),
);

// ---------- Người dùng ----------

final userStoreProvider = Provider(
  (ref) => UserStore(ref.watch(prefsProvider)),
);

final userProvider = NotifierProvider<UserNotifier, UserData>(UserNotifier.new);

class UserNotifier extends Notifier<UserData> {
  @override
  UserData build() {
    final data = ref.watch(userStoreProvider).read();
    language = data.settings.language;
    return data;
  }

  void _save(UserData data) {
    // Gán trước, để mọi nơi vẽ lại theo [state] là đã đúng tiếng.
    language = data.settings.language;
    state = data;
    unawaited(ref.read(userStoreProvider).write(data));
  }

  /// Nhận dữ liệu từ tài khoản.
  void replace(UserData data) => _save(data);

  void addPlace(Place place) {
    if (state.places.contains(place)) return;
    _save(state.copyWith(places: [...state.places, place]));
  }

  void insertPlace(int index, Place place) => _save(
    state.copyWith(
      places: [...state.places]
        ..insert(index.clamp(0, state.places.length), place),
    ),
  );

  void removePlace(Place place) => _save(
    state.copyWith(
      places: state.places.where((other) => other != place).toList(),
    ),
  );

  void movePlace(int from, int to) {
    final places = [...state.places];
    places.insert(to, places.removeAt(from));
    _save(state.copyWith(places: places));
  }

  void addRecent(Place place) => _save(
    state.copyWith(
      recent: [
        place,
        ...state.recent.where((other) => other != place),
      ].take(5).toList(),
    ),
  );

  void setUseLocation(bool value) => _save(state.copyWith(useLocation: value));

  void setSettings(AppSettings settings) =>
      _save(state.copyWith(settings: settings));
}

final unitsProvider = Provider(
  (ref) => Units(ref.watch(userProvider.select((user) => user.settings))),
);

// ---------- Vị trí của máy ----------

final currentPlaceProvider =
    AsyncNotifierProvider<CurrentPlaceNotifier, Place?>(
      CurrentPlaceNotifier.new,
    );

class CurrentPlaceNotifier extends AsyncNotifier<Place?> {
  static const _key = 'current_place';

  @override
  Future<Place?> build() async {
    final use = ref.watch(userProvider.select((user) => user.useLocation));
    if (!use) return null;
    final last = _read();
    if (last == null) return _find();
    unawaited(refresh(ask: true));
    return last;
  }

  Place? _read() {
    final text = ref.read(prefsProvider).getString(_key);
    if (text == null) return null;
    final place = Place.fromJson(jsonDecode(text) as Map<String, dynamic>);
    return _asCurrent(place);
  }

  Place _asCurrent(Place place) => Place(
    name: place.name,
    region: place.region,
    country: place.country,
    english: place.english,
    lat: place.lat,
    lon: place.lon,
    isCurrent: true,
  );

  Future<Place> _find({bool ask = true}) async {
    final (lat, lon) = await ref.read(locationServiceProvider).locate(ask: ask);
    final here = Place(name: '', lat: lat, lon: lon, isCurrent: true);
    final last = _read();
    if (last == here && last!.name != unnamedPlace) return last;

    final index = await ref.read(placeIndexProvider.future);
    var place = Place(name: unnamedPlace, lat: lat, lon: lon);
    try {
      place = await ref
          .read(weatherApiProvider)
          .nameOf(lat, lon, index.countries);
      await ref.read(prefsProvider).setString(_key, jsonEncode(place.toJson()));
    } on WeatherFailure {
      // Chưa lấy được tên thì vẫn xem được thời tiết, lần sau thử lại.
    }
    return _asCurrent(place);
  }

  /// Tìm lại vị trí. Nếu không được mà đã có vị trí cũ thì giữ vị trí cũ.
  Future<void> refresh({bool ask = false}) async {
    try {
      final place = await _find(ask: ask);
      if (state.valueOrNull != place) state = AsyncData(place);
    } catch (error, stack) {
      if (state.valueOrNull == null) state = AsyncError(error, stack);
    }
  }

  /// Bật xem theo vị trí. Báo [LocationFailure] nếu máy không cho.
  Future<void> turnOn() async {
    final place = await _find();
    await ref.read(prefsProvider).setString(_key, jsonEncode(place.toJson()));
    ref.read(userProvider.notifier).setUseLocation(true);
  }

  Future<void> turnOff() async {
    ref.read(userProvider.notifier).setUseLocation(false);
    await ref.read(prefsProvider).remove(_key);
  }
}

// ---------- Thời tiết ----------

class WeatherView {
  const WeatherView(this.report, {this.failure});

  final WeatherReport report;

  /// Lần tải mới nhất bị lỗi, [report] là dữ liệu cũ còn giữ trong máy.
  final WeatherFailure? failure;
}

final weatherProvider =
    AsyncNotifierProvider.family<WeatherNotifier, WeatherView, Place>(
      WeatherNotifier.new,
    );

class WeatherNotifier extends FamilyAsyncNotifier<WeatherView, Place> {
  Future<void>? _loading;

  @override
  Future<WeatherView> build(Place arg) async {
    final saved = ref.read(weatherCacheProvider).read(arg);
    if (saved == null) return WeatherView(await _fetch());
    if (saved.age > freshFor) unawaited(refresh());
    return WeatherView(saved);
  }

  Future<WeatherReport> _fetch() async {
    final report = await ref.read(weatherApiProvider).report(arg);
    unawaited(ref.read(weatherCacheProvider).write(arg, report));
    return report;
  }

  Future<void> refresh() =>
      _loading ??= _refresh().whenComplete(() => _loading = null);

  Future<void> _refresh() async {
    if (!state.hasValue) state = const AsyncLoading();
    try {
      state = AsyncData(WeatherView(await _fetch()));
    } on WeatherFailure catch (failure, stack) {
      final old = state.valueOrNull;
      state = old == null
          ? AsyncError(failure, stack)
          : AsyncData(WeatherView(old.report, failure: failure));
    }
  }

  Future<void> refreshIfOld() async {
    final view = state.valueOrNull;
    if (state.isLoading) return;
    if (view == null || view.failure != null || view.report.age > freshFor) {
      await refresh();
    }
  }
}

/// Thời tiết thường thấy vào [day] ở một nơi, tải một lần mỗi ngày.
final climateProvider = FutureProvider.autoDispose
    .family<Climate, (Place, DateTime)>((ref, key) async {
      final (place, day) = key;
      final cache = ref.read(weatherCacheProvider);
      final saved = cache.climate(place, day);
      if (saved != null) return saved;
      final climate = await ref
          .read(weatherApiProvider)
          .more
          .climate(place, day);
      unawaited(cache.writeClimate(place, day, climate));
      return climate;
    });

/// Nơi dùng cho thông báo: vị trí của máy, nếu không có thì thành phố đầu.
final noticePlaceProvider = Provider<Place?>((ref) {
  final current = ref.watch(currentPlaceProvider).valueOrNull;
  if (current != null) return current;
  return ref.watch(userProvider.select((user) => user.places.firstOrNull));
});

/// Máy có cho app báo đúng giờ không.
final onTimeProvider = FutureProvider<bool>(
  (ref) => ref.watch(notificationServiceProvider).canBeOnTime(),
);

/// Đặt lại thông báo mỗi khi cài đặt hoặc dự báo thay đổi.
final noticeSchedulerProvider = Provider<void>((ref) {
  final service = ref.watch(notificationServiceProvider);
  if (!service.isSupported) return;
  final settings = ref.watch(userProvider.select((user) => user.settings));
  final place = ref.watch(noticePlaceProvider);
  if (!settings.rainAlert && !settings.morningForecast) {
    unawaited(service.replaceAll(const []));
    return;
  }
  final onTime = ref.watch(onTimeProvider).valueOrNull;
  if (place == null || onTime == null) return;
  final report = ref.watch(weatherProvider(place)).valueOrNull?.report;
  if (report == null) return;
  unawaited(
    service.replaceAll(
      planNotices(report, place, settings, onTime: onTime),
      onTime: onTime,
    ),
  );
});

/// Nhiệt độ của một điểm trên bản đồ. Nơi đã có dự báo thì dùng luôn. Tải
/// được thì giữ 10 phút, còn lỗi thì lần mở bản đồ sau tải lại.
final pinTemperatureProvider = FutureProvider.autoDispose
    .family<double?, Place>((ref, place) async {
      final saved = ref.read(weatherCacheProvider).read(place);
      if (saved != null && saved.age < freshFor) return saved.temp;
      final keep = ref.keepAlive();
      final timer = Timer(freshFor, keep.close);
      ref.onDispose(timer.cancel);
      try {
        return await ref.read(weatherApiProvider).temperature(place);
      } on WeatherFailure {
        keep.close();
        return null;
      }
    });

/// Trang đang mở ở màn chính.
final selectedPageProvider = StateProvider<int>((ref) => 0);
