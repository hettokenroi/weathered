import 'dart:math' as math;

import '../utils/language.dart';
import '../utils/moon.dart';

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

  /// Mã của Tổ chức Khí tượng Thế giới, Open-Meteo dùng loại này.
  factory Condition.fromWmo(int code, {bool isNight = false}) =>
      Condition(switch (code) {
        0 => 800,
        1 => 801,
        2 => 802,
        3 => 804,
        45 || 48 => 741,
        51 || 53 || 55 => 300,
        56 || 57 || 66 || 67 => 511,
        61 => 500,
        63 => 501,
        65 => 502,
        71 || 77 => 600,
        73 => 601,
        75 => 602,
        80 => 520,
        81 => 521,
        82 => 522,
        85 => 620,
        86 => 622,
        >= 95 => 201,
        _ => 804,
      }, isNight: isNight);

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
    < 300 => tr('Có dông', 'Thunderstorms'),
    < 500 => tr('Mưa phùn', 'Drizzle'),
    500 => tr('Mưa nhẹ', 'Light rain'),
    501 => tr('Mưa vừa', 'Moderate rain'),
    511 => tr('Mưa băng', 'Freezing rain'),
    520 => tr('Mưa rào nhẹ', 'Light showers'),
    521 || 531 => tr('Mưa rào', 'Showers'),
    < 600 => tr('Mưa to', 'Heavy rain'),
    600 => tr('Tuyết nhẹ', 'Light snow'),
    602 || 622 => tr('Tuyết dày', 'Heavy snow'),
    >= 611 && <= 616 => tr('Mưa tuyết', 'Sleet'),
    < 700 => tr('Có tuyết', 'Snow'),
    701 => tr('Sương mù nhẹ', 'Mist'),
    711 => tr('Có khói', 'Smoke'),
    721 => tr('Trời mù', 'Haze'),
    731 || 751 || 761 => tr('Có bụi', 'Dust'),
    762 => tr('Tro núi lửa', 'Volcanic ash'),
    771 => tr('Gió giật', 'Squalls'),
    781 => tr('Lốc xoáy', 'Tornado'),
    < 800 => tr('Sương mù', 'Fog'),
    800 => isNight ? tr('Trời quang', 'Clear') : tr('Trời nắng', 'Sunny'),
    801 => tr('Ít mây', isNight ? 'Mostly clear' : 'Mostly sunny'),
    802 => tr('Có mây', 'Partly cloudy'),
    _ => tr('Nhiều mây', 'Cloudy'),
  };
}

class HourForecast {
  const HourForecast({
    required this.time,
    required this.temp,
    required this.feelsLike,
    required this.uvi,
    required this.rainChance,
    required this.rainMm,
    required this.humidity,
    required this.dewPoint,
    required this.pressure,
    required this.visibility,
    required this.windSpeed,
    required this.windGust,
    required this.windDegrees,
    required this.condition,
    this.measured = true,
  });

  factory HourForecast.fromJson(Map<String, dynamic> json, int offset) {
    double fallen(Object? amount) => amount is Map ? _num(amount['1h']) : 0;
    final wind = _num(json['wind_speed']);
    return HourForecast(
      time: localTime(json['dt'] as int, offset),
      temp: _num(json['temp']),
      feelsLike: _num(json['feels_like']),
      uvi: _num(json['uvi']),
      rainChance: _num(json['pop']),
      rainMm: fallen(json['rain']) + fallen(json['snow']),
      humidity: _num(json['humidity']),
      dewPoint: _num(json['dew_point']),
      pressure: _num(json['pressure']),
      visibility: _num(json['visibility'], 10000),
      windSpeed: wind,
      windGust: _num(json['wind_gust'], wind),
      windDegrees: _num(json['wind_deg']),
      condition: Condition.fromJson(json['weather']),
    );
  }

  static const openMeteoFields = [
    'temperature_2m', 'apparent_temperature', 'relative_humidity_2m', //
    'dew_point_2m', 'pressure_msl', 'wind_speed_10m', 'wind_gusts_10m',
    'wind_direction_10m', 'precipitation', 'precipitation_probability',
    'visibility', 'uv_index', 'weather_code', 'is_day',
  ];

  factory HourForecast.fromOpenMeteo(
    Map<String, dynamic> hourly,
    int index,
    int offset,
  ) {
    double at(String field, [double fallback = 0]) =>
        _num((hourly[field] as List)[index], fallback);
    return HourForecast(
      time: localTime((hourly['time'] as List)[index] as int, offset),
      temp: at('temperature_2m'),
      feelsLike: at('apparent_temperature'),
      uvi: at('uv_index'),
      rainChance: at('precipitation_probability') / 100,
      rainMm: at('precipitation'),
      humidity: at('relative_humidity_2m'),
      dewPoint: at('dew_point_2m'),
      pressure: at('pressure_msl'),
      visibility: at('visibility', 10000),
      windSpeed: at('wind_speed_10m'),
      windGust: at('wind_gusts_10m'),
      windDegrees: at('wind_direction_10m'),
      condition: Condition.fromWmo(
        at('weather_code').round(),
        isNight: at('is_day') == 0,
      ),
      measured: false,
    );
  }

  final DateTime time;
  final double temp;
  final double feelsLike;
  final double uvi;

  /// Khả năng mưa, từ 0 đến 1.
  final double rainChance;
  final double rainMm;
  final double humidity;
  final double dewPoint;
  final double pressure;
  final double visibility;
  final double windSpeed;
  final double windGust;
  final double windDegrees;
  final Condition condition;

  /// Lấy từ OpenWeather, cùng nguồn với các con số chính. Giờ bù từ
  /// Open-Meteo thì là false.
  final bool measured;

  /// Dời số liệu theo độ lệch giữa hai nguồn ở chỗ nối, [part] từ 0 đến 1.
  HourForecast _shifted(HourForecast here, HourForecast there, double part) {
    double move(double value, double a, double b) => value + (a - b) * part;
    return HourForecast(
      time: time,
      temp: move(temp, here.temp, there.temp),
      feelsLike: move(feelsLike, here.feelsLike, there.feelsLike),
      uvi: uvi,
      rainChance: rainChance,
      rainMm: rainMm,
      humidity: move(humidity, here.humidity, there.humidity).clamp(0, 100),
      dewPoint: move(dewPoint, here.dewPoint, there.dewPoint),
      pressure: move(pressure, here.pressure, there.pressure),
      visibility: visibility,
      windSpeed: windSpeed,
      windGust: windGust,
      windDegrees: windDegrees,
      condition: condition,
      measured: false,
    );
  }

  HourForecast _withRain(double amount, double chance) => HourForecast(
    time: time,
    temp: temp,
    feelsLike: feelsLike,
    uvi: uvi,
    rainChance: chance,
    rainMm: amount,
    humidity: humidity,
    dewPoint: dewPoint,
    pressure: pressure,
    visibility: visibility,
    windSpeed: windSpeed,
    windGust: windGust,
    windDegrees: windDegrees,
    condition: condition,
    measured: measured,
  );

  /// OpenWeather chỉ đo tầm nhìn tới 10 km và có giờ thiếu gió giật.
  HourForecast _filled(HourForecast other) => HourForecast(
    time: time,
    temp: temp,
    feelsLike: feelsLike,
    uvi: uvi,
    rainChance: rainChance,
    rainMm: rainMm,
    humidity: humidity,
    dewPoint: dewPoint,
    pressure: pressure,
    visibility: visibility >= 10000 && other.visibility > visibility
        ? other.visibility
        : visibility,
    windSpeed: windSpeed,
    windGust: windGust > windSpeed || other.windGust < windSpeed
        ? windGust
        : other.windGust,
    windDegrees: windDegrees,
    condition: condition,
  );

  /// Ghép hai nguồn thành một dải liền, đường nối không bị gãy.
  static List<HourForecast> join(
    List<HourForecast> main,
    List<HourForecast> extra,
  ) {
    if (extra.isEmpty || main.isEmpty) return main;
    final known = {for (final hour in main) hour.time: hour};
    final other = {for (final hour in extra) hour.time: hour};
    final first = main.first, last = main.last;
    final firstOther = other[first.time], lastOther = other[last.time];
    HourForecast fit(HourForecast hour) {
      if (hour.time.isBefore(first.time) && firstOther != null) {
        final gap = first.time.difference(hour.time).inHours;
        return hour._shifted(first, firstOther, (1 - gap / 10).clamp(0, 1));
      }
      if (hour.time.isAfter(last.time) && lastOther != null) {
        final gap = hour.time.difference(last.time).inHours;
        return hour._shifted(last, lastOther, (1 - gap / 24).clamp(0, 1));
      }
      return hour;
    }

    return [
      for (final hour in extra)
        if (!known.containsKey(hour.time)) fit(hour),
      for (final hour in main)
        other[hour.time] == null ? hour : hour._filled(other[hour.time]!),
    ]..sort((a, b) => a.time.compareTo(b.time));
  }
}

class DayForecast {
  static const openMeteoFields = [
    'weather_code', 'temperature_2m_max', 'temperature_2m_min', //
    'sunrise', 'sunset', 'uv_index_max', 'precipitation_sum',
    'precipitation_probability_max',
  ];

  /// Ngày nằm ngoài tầm của OpenWeather, [hours] là các giờ của ngày đó.
  DayForecast.fromOpenMeteo(
    Map<String, dynamic> daily,
    int index,
    int offset,
    List<HourForecast> hours,
  ) : date = _day(localTime((daily['time'] as List)[index] as int, offset)),
      min = _num((daily['temperature_2m_min'] as List)[index]),
      max = _num((daily['temperature_2m_max'] as List)[index]),
      parts = {
        for (final hour in const [6, 12, 18, 24])
          hour: hours[math.min(hour, hours.length - 1)].temp,
      },
      feelsLikeParts = {
        for (final hour in const [6, 12, 18, 24])
          hour: hours[math.min(hour, hours.length - 1)].feelsLike,
      },
      uvi = _num((daily['uv_index_max'] as List)[index]),
      rainChance =
          _num((daily['precipitation_probability_max'] as List)[index]) / 100,
      rainMm = _num((daily['precipitation_sum'] as List)[index]),
      moonPhase = MoonState.at(
        DateTime.fromMillisecondsSinceEpoch(
          ((daily['time'] as List)[index] as int) * 1000 + 43200000,
        ),
      ).phase,
      sunrise = _time((daily['sunrise'] as List)[index], offset),
      sunset = _time((daily['sunset'] as List)[index], offset),
      condition = Condition.fromWmo(
        _num((daily['weather_code'] as List)[index]).round(),
      );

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
      _gust = data['current']['wind_gust'] as num?,
      condition = Condition.fromJson(data['current']['weather']),
      hours = [
        for (final hour in data['hourly'] as List)
          HourForecast.fromJson(hour, data['timezone_offset'] as int),
      ],
      _days = [
        for (final day in data['daily'] as List)
          DayForecast.fromJson(day, data['timezone_offset'] as int),
      ],
      air = _raw['air'] == null ? null : AirQuality.fromJson(_raw['air']);

  factory WeatherReport.fromApi(
    Map<String, dynamic> oneCall,
    Map<String, dynamic>? air, [
    Map<String, dynamic>? more,
  ]) => WeatherReport.fromJson({
    'at': clock().millisecondsSinceEpoch,
    'data': oneCall,
    'air': air,
    'more': ?more,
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
  final num? _gust;
  final Condition condition;

  /// Từng giờ trong 48 giờ tới.
  final List<HourForecast> hours;
  final List<DayForecast> _days;
  final AirQuality? air;

  Map<String, dynamic> toJson() => _raw;

  late final List<HourForecast> _extra = () {
    try {
      final hourly = _raw['more']['hourly'] as Map<String, dynamic>;
      return [
        for (var i = 0; i < (hourly['time'] as List).length; i++)
          HourForecast.fromOpenMeteo(hourly, i, offset),
      ];
    } catch (_) {
      // Thiếu phần bù thì app vẫn chạy như chỉ có OpenWeather.
      return const <HourForecast>[];
    }
  }();

  /// Có số liệu bù từ Open-Meteo hay không.
  bool get hasMore => _extra.isNotEmpty;

  /// Mọi giờ có số liệu: từ hôm qua đến ngày cuối nếu có phần bù.
  late final List<HourForecast> allHours = _matchRain([
    for (final hour in HourForecast.join(hours, _extra))
      hour.time == DateTime.utc(now.year, now.month, now.day, now.hour)
          ? _measuredNow(hour)
          : hour,
  ]);

  /// Tổng mưa của ngày lấy từ OpenWeather, còn giờ bù lấy từ Open-Meteo. Chỉnh
  /// các giờ bù cho cộng lại đúng tổng đó, để biểu đồ khớp với con số chính.
  List<HourForecast> _matchRain(List<HourForecast> all) {
    DateTime dateOf(DateTime t) => DateTime.utc(t.year, t.month, t.day);
    final known = <DateTime, double>{}, filled = <DateTime, double>{};
    for (final hour in all) {
      final sums = hour.measured ? known : filled;
      sums.update(
        dateOf(hour.time),
        (sum) => sum + hour.rainMm,
        ifAbsent: () => hour.rainMm,
      );
    }
    final byDate = {for (final day in _days) dateOf(day.date): day};
    HourForecast match(HourForecast hour) {
      final date = dateOf(hour.time);
      final day = byDate[date];
      if (hour.measured || day == null) return hour;
      final left = math.max(0.0, day.rainMm - (known[date] ?? 0));
      final sum = filled[date]!;
      return hour._withRain(
        sum > 0 ? hour.rainMm * left / sum : 0,
        // Một giờ không thể dễ mưa hơn cả ngày.
        math.min(hour.rainChance, day.rainChance),
      );
    }

    return [for (final hour in all) match(hour)];
  }

  /// Giờ này lấy theo số đo mới nhất, để biểu đồ khớp với con số chính.
  HourForecast _measuredNow(HourForecast hour) => HourForecast(
    time: hour.time,
    temp: temp,
    feelsLike: feelsLike,
    uvi: uvi,
    rainChance: hour.rainChance,
    rainMm: hour.rainMm,
    humidity: humidity.toDouble(),
    dewPoint: dewPoint,
    pressure: pressure,
    visibility: visibility < 10000 ? visibility : hour.visibility,
    windSpeed: windSpeed,
    windGust: math.max(_gust?.toDouble() ?? hour.windGust, windSpeed),
    windDegrees: windDegrees,
    condition: condition,
  );

  late final List<DayForecast> days = () {
    if (!hasMore) return _days;
    final last = _days.last.date;
    final daily = _raw['more']['daily'] as Map<String, dynamic>?;
    if (daily == null) return _days;
    final byDay = <DateTime, List<HourForecast>>{};
    for (final hour in _extra) {
      final t = hour.time;
      (byDay[DateTime.utc(t.year, t.month, t.day)] ??= []).add(hour);
    }
    return [
      ..._days,
      for (var i = 0; i < (daily['time'] as List).length; i++)
        if (DayForecast._day(localTime((daily['time'] as List)[i], offset))
            case final date when date.isAfter(last) && byDay[date] != null)
          DayForecast.fromOpenMeteo(daily, i, offset, byDay[date]!),
    ];
  }();

  HourForecast? _hourNow() {
    final from = now.subtract(const Duration(hours: 1));
    return allHours.where((hour) => hour.time.isAfter(from)).firstOrNull;
  }

  /// Gió giật lúc này, tính bằng m/s.
  double get windGust {
    final gust = _gust?.toDouble() ?? _hourNow()?.windGust ?? windSpeed;
    return math.max(gust, windSpeed);
  }

  /// Tầm nhìn lúc này. OpenWeather dừng ở 10 km nên xa hơn thì lấy phần bù.
  double get farthestView {
    final other = _hourNow()?.visibility ?? 0;
    return visibility >= 10000 && other > visibility ? other : visibility;
  }

  /// Đồng hồ của máy từng bị chỉnh thì lúc tải có thể nằm ở tương lai. Khi đó
  /// coi như đã cũ để tải lại.
  Duration get age {
    final age = clock().difference(fetchedAt);
    return age < const Duration(minutes: -1) ? const Duration(days: 365) : age;
  }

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
