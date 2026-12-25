/// Đồng hồ của app. Test thay hàm này để có giờ cố định.
DateTime Function() clock = DateTime.now;

/// Giờ tại một nơi, [offset] là số giây lệch so với UTC (Việt Nam là 25200).
/// Kết quả mang cờ UTC nhưng các số giờ, ngày là giờ địa phương.
DateTime localTime(int dt, int offset) =>
    DateTime.fromMillisecondsSinceEpoch((dt + offset) * 1000, isUtc: true);

double _num(Object? value, [double fallback = 0]) =>
    value is num ? value.toDouble() : fallback;

enum SkyKind { clear, partly, cloudy, rain, storm, snow, fog }

/// Trạng thái trời theo mã của OpenWeather.
class Condition {
  const Condition(this.id, {this.isNight = false});

  factory Condition.fromJson(Object? weather) {
    final first = (weather as List).first as Map<String, dynamic>;
    return Condition(
      first['id'] as int,
      isNight: (first['icon'] as String).endsWith('n'),
    );
  }

  final int id;
  final bool isNight;

  SkyKind get kind => switch (id) {
    < 300 => SkyKind.storm,
    < 600 => SkyKind.rain,
    < 700 => SkyKind.snow,
    < 800 => SkyKind.fog,
    800 => SkyKind.clear,
    <= 802 => SkyKind.partly,
    _ => SkyKind.cloudy,
  };

  bool get isWet =>
      kind == SkyKind.rain || kind == SkyKind.storm || kind == SkyKind.snow;

  String get text => switch (id) {
    < 300 => 'Có dông',
    < 500 => 'Mưa phùn',
    500 => 'Mưa nhẹ',
    501 => 'Mưa vừa',
    511 => 'Mưa băng',
    520 => 'Mưa rào nhẹ',
    521 || 531 => 'Mưa rào',
    < 600 => 'Mưa to',
    600 => 'Tuyết nhẹ',
    602 || 622 => 'Tuyết dày',
    >= 611 && <= 616 => 'Mưa tuyết',
    < 700 => 'Có tuyết',
    701 => 'Sương mù nhẹ',
    711 => 'Có khói',
    721 => 'Trời mù',
    731 || 751 || 761 => 'Có bụi',
    762 => 'Tro núi lửa',
    771 => 'Gió giật',
    781 => 'Lốc xoáy',
    < 800 => 'Sương mù',
    800 => isNight ? 'Trời quang' : 'Trời nắng',
    801 => 'Ít mây',
    802 => 'Có mây',
    _ => 'Nhiều mây',
  };
}

class HourForecast {
  HourForecast.fromJson(Map<String, dynamic> json, int offset)
    : time = localTime(json['dt'] as int, offset),
      temp = _num(json['temp']),
      feelsLike = _num(json['feels_like']),
      uvi = _num(json['uvi']),
      rainChance = _num(json['pop']),
      condition = Condition.fromJson(json['weather']);

  final DateTime time;
  final double temp;
  final double feelsLike;
  final double uvi;

  /// Khả năng mưa, từ 0 đến 1.
  final double rainChance;
  final Condition condition;
}

class DayForecast {
  DayForecast.fromJson(Map<String, dynamic> json, int offset)
    : date = _day(localTime(json['dt'] as int, offset)),
      min = _num(json['temp']['min']),
      max = _num(json['temp']['max']),
      parts = _parts(json['temp']),
      feelsLikeParts = _parts(json['feels_like']),
      uvi = _num(json['uvi']),
      rainChance = _num(json['pop']),
      rainMm = _num(json['rain']) + _num(json['snow']),
      moonPhase = _num(json['moon_phase']),
      sunrise = _time(json['sunrise'], offset),
      sunset = _time(json['sunset'], offset),
      condition = Condition.fromJson(json['weather']);

  static DateTime _day(DateTime t) => DateTime.utc(t.year, t.month, t.day);

  // Vùng cực có ngày mặt trời không mọc hoặc không lặn, API trả về 0.
  static DateTime? _time(Object? dt, int offset) =>
      dt is int && dt > 0 ? localTime(dt, offset) : null;

  static Map<int, double> _parts(Object? json) {
    final parts = json as Map<String, dynamic>;
    return {
      6: _num(parts['morn']),
      12: _num(parts['day']),
      18: _num(parts['eve']),
      24: _num(parts['night']),
    };
  }

  final DateTime date;
  final double min;
  final double max;

  /// Nhiệt độ lúc 6, 12, 18 và 24 giờ.
  final Map<int, double> parts;
  final Map<int, double> feelsLikeParts;
  final double uvi;
  final double rainChance;
  final double rainMm;

  /// 0 và 1 là trăng non, 0,5 là trăng tròn.
  final double moonPhase;
  final DateTime? sunrise;
  final DateTime? sunset;
  final Condition condition;
}

class AirQuality {
  AirQuality.fromJson(Map<String, dynamic> json)
    : level = (json['list'] as List).first['main']['aqi'] as int,
      pm25 = _num((json['list'] as List).first['components']['pm2_5']);

  /// 1 là tốt nhất, 5 là tệ nhất.
  final int level;
  final double pm25;
}

class WeatherReport {
  WeatherReport._(this._raw, Map<String, dynamic> data, this.fetchedAt)
    : offset = data['timezone_offset'] as int,
      temp = _num(data['current']['temp']),
      feelsLike = _num(data['current']['feels_like']),
      humidity = _num(data['current']['humidity']).round(),
      dewPoint = _num(data['current']['dew_point']),
      pressure = _num(data['current']['pressure']),
      visibility = _num(data['current']['visibility'], 10000),
      uvi = _num(data['current']['uvi']),
      windSpeed = _num(data['current']['wind_speed']),
      windDegrees = _num(data['current']['wind_deg']),
      condition = Condition.fromJson(data['current']['weather']),
      hours = [
        for (final hour in data['hourly'] as List)
          HourForecast.fromJson(hour, data['timezone_offset'] as int),
      ],
      days = [
        for (final day in data['daily'] as List)
          DayForecast.fromJson(day, data['timezone_offset'] as int),
      ],
      air = _raw['air'] == null ? null : AirQuality.fromJson(_raw['air']);

  factory WeatherReport.fromApi(
    Map<String, dynamic> oneCall,
    Map<String, dynamic>? air,
  ) => WeatherReport.fromJson({
    'at': clock().millisecondsSinceEpoch,
    'data': oneCall,
    'air': air,
  });

  factory WeatherReport.fromJson(Map<String, dynamic> json) => WeatherReport._(
    json,
    json['data'] as Map<String, dynamic>,
    DateTime.fromMillisecondsSinceEpoch(json['at'] as int),
  );

  final Map<String, dynamic> _raw;
  final DateTime fetchedAt;
  final int offset;
  final double temp;
  final double feelsLike;
  final int humidity;
  final double dewPoint;
  final double pressure;

  /// Tầm nhìn tính bằng mét, OpenWeather chỉ đo tới 10 km.
  final double visibility;
  final double uvi;

  /// Tốc độ gió tính bằng m/s.
  final double windSpeed;
  final double windDegrees;
  final Condition condition;
  final List<HourForecast> hours;
  final List<DayForecast> days;
  final AirQuality? air;

  Map<String, dynamic> toJson() => _raw;

  Duration get age => clock().difference(fetchedAt);

  /// Giờ hiện tại ở nơi này.
  DateTime get now => localTime(clock().millisecondsSinceEpoch ~/ 1000, offset);

  /// Các giờ chưa qua. Khi mất mạng lâu, dữ liệu cũ vẫn còn giờ đã qua.
  List<HourForecast> get upcomingHours {
    final from = now.subtract(const Duration(hours: 1));
    final rest = hours.where((hour) => hour.time.isAfter(from)).toList();
    return rest.isEmpty ? hours : rest;
  }

  List<DayForecast> get upcomingDays {
    final today = DateTime.utc(now.year, now.month, now.day);
    final rest = days.where((day) => !day.date.isBefore(today)).toList();
    return rest.isEmpty ? days : rest;
  }

  DayForecast get today => upcomingDays.first;
}
