import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../api/api_key.dart';
import 'open_meteo.dart';
import 'user_data.dart';
import 'vietnam.dart';
import 'weather_models.dart';

enum FailureKind { offline, server, limit }

class WeatherFailure implements Exception {
  const WeatherFailure(this.kind);
  final FailureKind kind;

  @override
  String toString() => 'WeatherFailure(${kind.name})';
}

class WeatherApi {
  WeatherApi(this._client) : more = OpenMeteo(_client);

  final http.Client _client;
  final OpenMeteo more;

  Future<dynamic> _get(String path, Map<String, String> query) async {
    final uri = Uri.https('api.openweathermap.org', path, {
      ...query,
      'appid': apiKey,
    });
    final http.Response response;
    try {
      response = await _client.get(uri).timeout(const Duration(seconds: 12));
    } catch (_) {
      // Không đưa lỗi gốc ra ngoài vì trong đó có địa chỉ kèm khoá API.
      throw const WeatherFailure(FailureKind.offline);
    }
    if (response.statusCode == 200) {
      return jsonDecode(utf8.decode(response.bodyBytes));
    }
    throw WeatherFailure(
      response.statusCode == 429 ? FailureKind.limit : FailureKind.server,
    );
  }

  Map<String, String> _at(double lat, double lon) => {
    'lat': lat.toStringAsFixed(4),
    'lon': lon.toStringAsFixed(4),
  };

  Future<WeatherReport> report(Place place) async {
    final at = _at(place.lat, place.lon);
    // Các yêu cầu chạy song song. Thiếu chất lượng không khí hay phần bù của
    // Open-Meteo thì vẫn hiện phần còn lại.
    final air = _get(
      '/data/2.5/air_pollution',
      at,
    ).then<Map<String, dynamic>?>((json) => json).catchError((_) => null);
    final extra = more
        .details(place)
        .then<Map<String, dynamic>?>((json) => json)
        .catchError((_) => null);
    final oneCall = await _get('/data/3.0/onecall', {
      ...at,
      'exclude': 'minutely,alerts',
      'units': 'metric',
    });
    final airJson = await air;
    final extraJson = await extra;
    try {
      return WeatherReport.fromApi(
        oneCall as Map<String, dynamic>,
        airJson,
        extraJson,
      );
    } catch (_) {
      // Dữ liệu trả về thiếu hoặc sai dạng.
      throw const WeatherFailure(FailureKind.server);
    }
  }

  /// Chỉ nhiệt độ hiện tại, dùng cho các điểm trên bản đồ.
  Future<double> temperature(Place place) async {
    final json = await _get('/data/2.5/weather', {
      ..._at(place.lat, place.lon),
      'units': 'metric',
    });
    return (json['main']['temp'] as num).toDouble();
  }

  Future<List<Place>> search(
    String query,
    Map<String, String> countries,
  ) async {
    final json = await _get('/geo/1.0/direct', {'q': query, 'limit': '5'});
    return [for (final item in json as List) _place(item, countries)];
  }

  Future<Place> nameOf(
    double lat,
    double lon,
    Map<String, String> countries,
  ) async {
    final json = await _get('/geo/1.0/reverse', {
      ..._at(lat, lon),
      'limit': '1',
    });
    final found = json as List;
    final place = found.isEmpty ? null : _place(found.first, countries);
    return Place(
      name: place?.name ?? unnamedPlace,
      english: place?.english ?? '',
      region: place?.region ?? '',
      country: place?.country ?? '',
      lat: lat,
      lon: lon,
      isCurrent: true,
    );
  }

  Place _place(Map<String, dynamic> json, Map<String, String> countries) {
    final code = json['country'] as String? ?? '';
    final names = json['local_names'] as Map<String, dynamic>? ?? const {};
    final name = json['name'] as String;
    return Place(
      name: shortPlaceName(names['vi'] as String? ?? name),
      english: code == 'VN' ? '' : names['en'] as String? ?? name,
      region: regionName(json['state'] as String? ?? '', code),
      country: countries[code] ?? code,
      lat: (json['lat'] as num).toDouble(),
      lon: (json['lon'] as num).toDouble(),
    );
  }
}

/// Giữ dự báo gần nhất của từng nơi để mở app là có ngay và xem được khi
/// mất mạng.
class WeatherCache {
  WeatherCache(this._prefs);

  final SharedPreferences _prefs;

  WeatherReport? read(Place place) {
    final text = _prefs.getString('weather:${place.key}');
    if (text == null) return null;
    try {
      return WeatherReport.fromJson(jsonDecode(text) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<void> write(Place place, WeatherReport report) =>
      _prefs.setString('weather:${place.key}', jsonEncode(report.toJson()));

  /// Trung bình nhiều năm, tính cho đúng ngày [today].
  Climate? climate(Place place, DateTime today) {
    try {
      final json = jsonDecode(_prefs.getString('climate:${place.key}')!);
      if (json['day'] != today.toIso8601String()) return null;
      return Climate.fromJson(json as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<void> writeClimate(Place place, DateTime today, Climate climate) =>
      _prefs.setString(
        'climate:${place.key}',
        jsonEncode({'day': today.toIso8601String(), ...climate.toJson()}),
      );

  /// Xoá dữ liệu của những nơi không còn trong danh sách.
  Future<void> keepOnly(Iterable<Place> places) async {
    final keep = {for (final place in places) place.key};
    for (final key in _prefs.getKeys().toList()) {
      final parts = key.split(':');
      if (const ['weather', 'climate'].contains(parts.first) &&
          !keep.contains(parts.last)) {
        await _prefs.remove(key);
      }
    }
  }
}
