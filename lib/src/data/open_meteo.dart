import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:http/http.dart' as http;

import 'user_data.dart';
import 'weather_api.dart';
import 'weather_models.dart';

/// Open-Meteo bù những gì OpenWeather không có: giờ đã qua trong ngày, từng
/// giờ của các ngày xa, số liệu nhiều năm và mưa sắp tới trên bản đồ.
/// Nguồn này miễn phí, không cần khoá, giấy phép CC BY 4.0.
class OpenMeteo {
  OpenMeteo(this._client);

  final http.Client _client;

  Future<dynamic> _get(
    String host,
    String path,
    Map<String, String> query,
  ) async {
    final http.Response response;
    try {
      response = await _client
          .get(Uri.https(host, path, query))
          .timeout(const Duration(seconds: 15));
    } catch (_) {
      throw const WeatherFailure(FailureKind.offline);
    }
    if (response.statusCode != 200) {
      throw WeatherFailure(
        response.statusCode == 429 ? FailureKind.limit : FailureKind.server,
      );
    }
    return jsonDecode(utf8.decode(response.bodyBytes));
  }

  // Làm tròn khoảng 1 km, không gửi vị trí chính xác của máy.
  static String _round(double value) => value.toStringAsFixed(2);

  /// Từng giờ từ hôm qua đến hết 10 ngày tới.
  Future<Map<String, dynamic>> details(Place place) async {
    final json = await _get('api.open-meteo.com', '/v1/forecast', {
      'latitude': _round(place.lat),
      'longitude': _round(place.lon),
      'timezone': 'auto',
      'timeformat': 'unixtime',
      'wind_speed_unit': 'ms',
      'past_days': '1',
      'forecast_days': '10',
      'hourly': HourForecast.openMeteoFields.join(','),
      'daily': DayForecast.openMeteoFields.join(','),
    });
    final map = json as Map<String, dynamic>;
    return {'hourly': map['hourly'], 'daily': map['daily']};
  }

  static String _date(DateTime day) => day.toIso8601String().substring(0, 10);

  /// Số liệu 10 năm quanh ngày [today], kèm mưa 30 ngày vừa rồi.
  Future<Climate> climate(Place place, DateTime today) async {
    final years = [for (var i = 10; i >= 1; i--) today.year - i];
    // Ngày 29 tháng 2 của năm thường thành 1 tháng 3, không sao.
    final days = [
      for (final year in years) DateTime.utc(year, today.month, today.day),
    ];
    final past = _get('archive-api.open-meteo.com', '/v1/archive', {
      'latitude': List.filled(years.length, _round(place.lat)).join(','),
      'longitude': List.filled(years.length, _round(place.lon)).join(','),
      'start_date': [
        for (final day in days) _date(day.subtract(const Duration(days: 29))),
      ].join(','),
      'end_date': [
        for (final day in days) _date(day.add(const Duration(days: 7))),
      ].join(','),
      'hourly': 'temperature_2m',
      'daily': 'temperature_2m_max,temperature_2m_min,precipitation_sum',
      'timezone': 'auto',
    });
    final recent = _get('api.open-meteo.com', '/v1/forecast', {
      'latitude': _round(place.lat),
      'longitude': _round(place.lon),
      'daily': 'precipitation_sum',
      'past_days': '29',
      'forecast_days': '1',
      'timezone': 'auto',
    });
    final results = await Future.wait([past, recent]);
    try {
      return Climate.fromOpenMeteo(
        [for (final year in results[0] as List) year as Map<String, dynamic>],
        results[1] as Map<String, dynamic>,
        today,
      );
    } catch (_) {
      throw const WeatherFailure(FailureKind.server);
    }
  }

  /// Dự báo từng giờ trên một lưới điểm phủ kín vùng đang xem.
  Future<ForecastGrid> grid(GridArea area) async {
    final points = area.points;
    final json = await _get('api.open-meteo.com', '/v1/forecast', {
      'latitude': [for (final (lat, _) in points) _round(lat)].join(','),
      'longitude': [for (final (_, lon) in points) _round(lon)].join(','),
      'hourly': [for (final field in GridField.values) field.key].join(','),
      'wind_speed_unit': 'ms',
      'timeformat': 'unixtime',
      'forecast_hours': '${ForecastGrid.hourCount}',
    });
    try {
      return ForecastGrid.fromOpenMeteo(area, json as List);
    } catch (_) {
      throw const WeatherFailure(FailureKind.server);
    }
  }
}

double _at(Object? value) => value is num ? value.toDouble() : 0;

/// Thời tiết thường thấy vào ngày này, tính từ 10 năm trước.
class Climate {
  const Climate({
    required this.high,
    required this.low,
    required this.hourLow,
    required this.hourHigh,
    required this.usualRain,
    required this.rain,
  });

  /// Lấy 7 ngày trước và 7 ngày sau của mỗi năm để tính nhiệt độ.
  factory Climate.fromOpenMeteo(
    List<Map<String, dynamic>> years,
    Map<String, dynamic> recent,
    DateTime today,
  ) {
    final highs = <double>[], lows = <double>[];
    final hours = List.generate(24, (_) => <double>[]);
    final usual = List<double>.filled(30, 0);
    for (final year in years) {
      final daily = year['daily'] as Map<String, dynamic>;
      final max = daily['temperature_2m_max'] as List;
      final min = daily['temperature_2m_min'] as List;
      final rain = daily['precipitation_sum'] as List;
      final temps = (year['hourly'] as Map)['temperature_2m'] as List;
      var total = 0.0;
      for (var i = 0; i < 30; i++) {
        total += _at(rain[i]);
        usual[i] += total / years.length;
      }
      for (var day = 22; day < 37; day++) {
        if (max[day] is! num || min[day] is! num) continue;
        highs.add(_at(max[day]));
        lows.add(_at(min[day]));
        for (var hour = 0; hour < 24; hour++) {
          final temp = temps[day * 24 + hour];
          if (temp is num) hours[hour].add(temp.toDouble());
        }
      }
    }
    var total = 0.0;
    return Climate(
      high: highs.reduce((a, b) => a + b) / highs.length,
      low: lows.reduce((a, b) => a + b) / lows.length,
      hourLow: [for (final hour in hours) _share(hour, 0.1)],
      hourHigh: [for (final hour in hours) _share(hour, 0.9)],
      usualRain: usual,
      rain: [
        for (final day in (recent['daily'] as Map)['precipitation_sum'] as List)
          total += _at(day),
      ],
    );
  }

  factory Climate.fromJson(Map<String, dynamic> json) {
    List<double> list(String key) => [
      for (final value in json[key] as List) (value as num).toDouble(),
    ];
    return Climate(
      high: (json['high'] as num).toDouble(),
      low: (json['low'] as num).toDouble(),
      hourLow: list('hourLow'),
      hourHigh: list('hourHigh'),
      usualRain: list('usualRain'),
      rain: list('rain'),
    );
  }

  static double _share(List<double> values, double part) {
    values.sort();
    return values[(part * (values.length - 1)).round()];
  }

  /// Trung bình mức cao nhất và thấp nhất của ngày.
  final double high;
  final double low;

  /// Khoảng thường gặp của từng giờ, bỏ 10% nóng nhất và lạnh nhất.
  final List<double> hourLow;
  final List<double> hourHigh;

  /// Mưa cộng dồn qua 30 ngày, tính bằng mm.
  final List<double> usualRain;
  final List<double> rain;

  Map<String, dynamic> toJson() {
    List<double> short(List<double> list) => [
      for (final value in list) double.parse(value.toStringAsFixed(2)),
    ];
    return {
      'high': high,
      'low': low,
      'hourLow': short(hourLow),
      'hourHigh': short(hourHigh),
      'usualRain': short(usualRain),
      'rain': short(rain),
    };
  }
}

/// Vùng chữ nhật trên bản đồ. Các hàng cách đều nhau trên bản đồ phẳng, nên
/// hình vẽ từ lưới đặt lên là khớp.
class GridArea {
  const GridArea({
    required this.north,
    required this.south,
    required this.west,
    required this.east,
    this.rows = 15,
    this.columns = 11,
  });

  final double north;
  final double south;
  final double west;
  final double east;
  final int rows;
  final int columns;

  static double flat(double lat) =>
      math.log(math.tan(math.pi / 4 + lat * math.pi / 360));
  static double round(double flat) =>
      (2 * math.atan(math.exp(flat)) - math.pi / 2) * 180 / math.pi;

  List<(double, double)> get points {
    final top = flat(north), bottom = flat(south);
    return [
      for (var row = 0; row < rows; row++)
        for (var column = 0; column < columns; column++)
          (
            round(top + (bottom - top) * row / (rows - 1)),
            // Kinh độ có thể vượt 180 khi kéo bản đồ vòng qua Thái Bình Dương.
            _wrap(west + (east - west) * column / (columns - 1)),
          ),
    ];
  }

  static double _wrap(double lon) => lon - ((lon + 180) / 360).floor() * 360;

  bool overlaps(GridArea other) =>
      north > other.south &&
      south < other.north &&
      west < other.east &&
      east > other.west;

  bool contains(GridArea other) =>
      north >= other.north &&
      south <= other.south &&
      west <= other.west &&
      east >= other.east;

  double get width => east - west;
}

class ForecastGrid {
  const ForecastGrid(this.area, this.times, this._values);

  factory ForecastGrid.fromOpenMeteo(GridArea area, List<dynamic> points) {
    final hourly = [for (final point in points) point['hourly'] as Map];
    if (hourly.length != area.rows * area.columns) {
      throw const FormatException('thiếu điểm');
    }
    return ForecastGrid(
      area,
      [
        for (final time in hourly.first['time'] as List)
          DateTime.fromMillisecondsSinceEpoch((time as int) * 1000),
      ],
      {
        for (final field in GridField.values)
          field: [
            for (final point in hourly)
              [for (final value in point[field.key] as List) _at(value)],
          ],
      },
    );
  }

  static const hourCount = 25;

  final GridArea area;
  final List<DateTime> times;

  /// Theo điểm rồi theo giờ.
  final Map<GridField, List<List<double>>> _values;

  double value(GridField field, int hour, int row, int column) =>
      _values[field]![row.clamp(0, area.rows - 1) * area.columns +
          column.clamp(0, area.columns - 1)][hour];
}

enum GridField {
  rain('precipitation'),
  temperature('temperature_2m'),
  wind('wind_speed_10m'),
  clouds('cloud_cover');

  const GridField(this.key);

  /// Tên trong dữ liệu của Open-Meteo.
  final String key;
}
