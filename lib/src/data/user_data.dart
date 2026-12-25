import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../utils/language.dart';
import 'english_names.dart';
import 'vietnam.dart';

/// Một nơi xem thời tiết. Hai nơi cách nhau dưới khoảng 1 km coi như một.
class Place {
  const Place({
    required this.name,
    required this.lat,
    required this.lon,
    this.region = '',
    this.country = '',
    this.english = '',
    this.isCurrent = false,
  });

  factory Place.fromJson(Map<String, dynamic> json) => Place(
    name: json['name'] as String,
    region: json['region'] as String? ?? '',
    country: json['country'] as String? ?? '',
    english: json['english'] as String? ?? '',
    lat: (json['lat'] as num).toDouble(),
    lon: (json['lon'] as num).toDouble(),
  );

  /// Tên được lưu bằng tiếng Việt. Muốn hiện lên màn hình thì dùng [label].
  final String name;

  /// Tỉnh, thành phố hoặc bang.
  final String region;
  final String country;

  /// Tên tiếng Anh do OpenWeather cho, chỉ có ở nơi tìm từ mạng.
  final String english;
  final double lat;
  final double lon;

  /// Đây là vị trí của máy chứ không phải thành phố đã lưu.
  final bool isCurrent;

  String get key => '${lat.toStringAsFixed(2)},${lon.toStringAsFixed(2)}';

  /// Tên theo tiếng đang dùng.
  String get label => tr(name, englishName);

  /// Tỉnh và nước, theo tiếng đang dùng.
  String get subtitle => tr(
    _join([if (region != name) region, country]),
    _join([
      if (region != name) _english(region),
      englishCountries[country] ?? country,
    ]),
  );

  String get englishName => english.isNotEmpty ? english : _english(name);

  String _english(String text) => country.isEmpty || country == 'Việt Nam'
      ? plainPlaceName(text)
      : englishCities[country]?[text] ?? text;

  static String _join(List<String> parts) =>
      parts.where((part) => part.isNotEmpty).join(', ');

  Map<String, dynamic> toJson() => {
    'name': name,
    'region': region,
    'country': country,
    if (english.isNotEmpty) 'english': english,
    'lat': lat,
    'lon': lon,
  };

  @override
  bool operator ==(Object other) =>
      other is Place && other.key == key && other.isCurrent == isCurrent;

  @override
  int get hashCode => Object.hash(key, isCurrent);
}

enum TempUnit {
  celsius('°C'),
  fahrenheit('°F');

  const TempUnit(this.label);
  final String label;
}

enum WindUnit {
  kmh('km/h', 3.6),
  ms('m/s', 1),
  mph('mph', 2.23694);

  const WindUnit(this.label, this.perMs);
  final String label;
  final double perMs;
}

enum PressureUnit {
  hpa('hPa', 1),
  mmhg('mmHg', 0.750062);

  const PressureUnit(this.label, this.perHpa);
  final String label;
  final double perHpa;
}

enum RainUnit {
  mm('mm', 1),
  inch('inch', 0.0393701);

  const RainUnit(this.label, this.perMm);
  final String label;
  final double perMm;
}

T _enumNamed<T extends Enum>(List<T> values, Object? name) => values.firstWhere(
  (value) => value.name == name,
  orElse: () => values.first,
);

class AppSettings {
  const AppSettings({
    this.language = AppLanguage.vi,
    this.temp = TempUnit.celsius,
    this.wind = WindUnit.kmh,
    this.pressure = PressureUnit.hpa,
    this.rain = RainUnit.mm,
    this.rainAlert = false,
    this.morningForecast = false,
    this.morningMinutes = 6 * 60 + 30,
  });

  factory AppSettings.fromJson(Map<String, dynamic> json) => AppSettings(
    language: _enumNamed(AppLanguage.values, json['language']),
    temp: _enumNamed(TempUnit.values, json['temp']),
    wind: _enumNamed(WindUnit.values, json['wind']),
    pressure: _enumNamed(PressureUnit.values, json['pressure']),
    rain: _enumNamed(RainUnit.values, json['rain']),
    rainAlert: json['rainAlert'] as bool? ?? false,
    morningForecast: json['morningForecast'] as bool? ?? false,
    morningMinutes: json['morningMinutes'] as int? ?? 6 * 60 + 30,
  );

  final AppLanguage language;
  final TempUnit temp;
  final WindUnit wind;
  final PressureUnit pressure;
  final RainUnit rain;
  final bool rainAlert;
  final bool morningForecast;

  /// Giờ gửi dự báo mỗi sáng, tính bằng phút từ 0 giờ.
  final int morningMinutes;

  AppSettings copyWith({
    AppLanguage? language,
    TempUnit? temp,
    WindUnit? wind,
    PressureUnit? pressure,
    RainUnit? rain,
    bool? rainAlert,
    bool? morningForecast,
    int? morningMinutes,
  }) => AppSettings(
    language: language ?? this.language,
    temp: temp ?? this.temp,
    wind: wind ?? this.wind,
    pressure: pressure ?? this.pressure,
    rain: rain ?? this.rain,
    rainAlert: rainAlert ?? this.rainAlert,
    morningForecast: morningForecast ?? this.morningForecast,
    morningMinutes: morningMinutes ?? this.morningMinutes,
  );

  Map<String, dynamic> toJson() => {
    'language': language.name,
    'temp': temp.name,
    'wind': wind.name,
    'pressure': pressure.name,
    'rain': rain.name,
    'rainAlert': rainAlert,
    'morningForecast': morningForecast,
    'morningMinutes': morningMinutes,
  };
}

/// Mọi thứ thuộc về người dùng: thành phố đã lưu, cài đặt, tìm gần đây.
class UserData {
  const UserData({
    this.places = const [],
    this.recent = const [],
    this.useLocation = false,
    this.settings = const AppSettings(),
  });

  factory UserData.fromJson(Map<String, dynamic> json) {
    List<Place> places(String key) => [
      for (final place in json[key] as List? ?? const [])
        Place.fromJson(place as Map<String, dynamic>),
    ];
    return UserData(
      places: places('places'),
      recent: places('recent'),
      useLocation: json['useLocation'] as bool? ?? false,
      settings: AppSettings.fromJson(
        json['settings'] as Map<String, dynamic>? ?? const {},
      ),
    );
  }

  final List<Place> places;
  final List<Place> recent;
  final bool useLocation;
  final AppSettings settings;

  UserData copyWith({
    List<Place>? places,
    List<Place>? recent,
    bool? useLocation,
    AppSettings? settings,
  }) => UserData(
    places: places ?? this.places,
    recent: recent ?? this.recent,
    useLocation: useLocation ?? this.useLocation,
    settings: settings ?? this.settings,
  );

  Map<String, dynamic> toJson() => {
    'places': [for (final place in places) place.toJson()],
    'recent': [for (final place in recent) place.toJson()],
    'useLocation': useLocation,
    'settings': settings.toJson(),
  };
}

/// Cất [UserData] trên máy. Đây luôn là bản app đọc khi mở, tài khoản chỉ
/// khớp thêm vào (xem state/account.dart).
class UserStore {
  UserStore(this._prefs);

  static const _key = 'user_data';
  final SharedPreferences _prefs;

  UserData read() {
    final text = _prefs.getString(_key);
    if (text == null) return const UserData();
    try {
      return UserData.fromJson(jsonDecode(text) as Map<String, dynamic>);
    } catch (_) {
      return const UserData();
    }
  }

  Future<void> write(UserData data) =>
      _prefs.setString(_key, jsonEncode(data.toJson()));
}
