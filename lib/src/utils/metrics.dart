import 'dart:math' as math;

import '../data/weather_models.dart';
import 'language.dart';
import 'weather_text.dart';

/// Các loại số liệu xem được từng giờ trong tấm chi tiết.
enum Metric {
  temperature,
  uv,
  wind,
  rain,
  humidity,
  visibility,
  pressure;

  String get label => switch (this) {
    temperature => tr('Nhiệt độ', 'Temperature'),
    uv => tr('Chỉ số UV', 'UV index'),
    wind => tr('Gió', 'Wind'),
    rain => tr('Lượng mưa', 'Precipitation'),
    humidity => tr('Độ ẩm', 'Humidity'),
    visibility => tr('Tầm nhìn', 'Visibility'),
    pressure => tr('Áp suất', 'Pressure'),
  };

  String get aboutTitle => switch (this) {
    temperature => tr('Nhiệt độ cảm nhận là gì', 'About “feels like”'),
    uv => tr('Chỉ số UV là gì', 'What is the UV index?'),
    wind => tr('Tốc độ gió và gió giật', 'About wind and gusts'),
    rain => tr('Khả năng mưa là gì', 'About chance of rain'),
    humidity => tr('Độ ẩm và điểm sương', 'About humidity and dew point'),
    visibility => tr('Tầm nhìn là gì', 'About visibility'),
    pressure => tr('Áp suất không khí là gì', 'About air pressure'),
  };

  String get about => switch (this) {
    temperature => tr(
      'Cảm nhận là mức nóng lạnh mà cơ thể thấy, tính từ nhiệt độ, độ ẩm và '
          'gió. Ẩm nhiều thì oi hơn, gió mạnh thì lạnh hơn.',
      'Feels like is how warm or cold your body senses the air, based on '
          'temperature, humidity and wind. Humid air feels hotter, and wind '
          'makes it feel colder.',
    ),
    uv => tr(
      'Con số cho biết tia cực tím mạnh tới đâu. Số càng cao thì da càng '
          'nhanh bị cháy nắng.',
      'It tells you how strong the sun’s ultraviolet rays are. The higher '
          'the number, the faster skin burns.',
    ),
    wind => tr(
      'Tốc độ gió là mức trung bình trong vài phút. Gió giật là lúc gió mạnh '
          'lên đột ngột, thường kéo dài dưới 20 giây. Mũi tên chỉ hướng gió '
          'thổi đi.',
      'Wind speed is the average over a few minutes. A gust is a sudden '
          'burst, usually shorter than 20 seconds. The arrows point the way '
          'the wind is blowing.',
    ),
    rain => tr(
      'Phần trăm cho biết khả năng có mưa trong giờ đó. Cột càng cao thì mưa '
          'càng nhiều.',
      'The percentage is how likely it is to rain in that hour. Taller bars '
          'mean more rain.',
    ),
    humidity => tr(
      'Độ ẩm cho biết không khí chứa bao nhiêu hơi nước so với mức tối đa. '
          'Điểm sương càng cao thì trời càng oi, từ 24° trở lên là rất oi.',
      'Humidity is how much water vapor the air holds compared with the most '
          'it could hold. The higher the dew point, the muggier it feels.',
    ),
    visibility => tr(
      'Khoảng cách xa nhất mà bạn còn nhìn rõ một vật. Sương mù, mưa to và '
          'khói bụi làm tầm nhìn giảm. Từ 10 km trở lên là rất rõ.',
      'The farthest distance at which you can clearly see an object. Fog, '
          'heavy rain and smoke reduce it. 10 km or more is very clear.',
    ),
    pressure => tr(
      'Áp suất giảm nhanh thường báo sắp có mưa gió. Áp suất tăng thường báo '
          'trời sẽ đẹp lên.',
      'A quick drop in pressure often means rain or wind is coming. Rising '
          'pressure often means the weather will improve.',
    ),
  };
}

/// So một ngày với ngày liền trước.
class DayComparison {
  const DayComparison({
    required this.text,
    required this.names,
    required this.values,
    required this.parts,
  });

  final String text;

  /// Ngày đang xem rồi tới ngày trước đó.
  final (String, String) names;
  final (String, String) values;

  /// Bề dài của hai thanh, từ 0 đến 1.
  final (double, double) parts;
}

/// Số liệu một ngày của một loại, đã đổi sang đơn vị người dùng chọn.
class MetricDay {
  MetricDay(
    this.report,
    this.day,
    this.metric,
    this.units, {
    this.feelsLike = false,
  });

  final WeatherReport report;
  final DayForecast day;
  final Metric metric;
  final Units units;

  /// Chỉ dùng cho nhiệt độ.
  final bool feelsLike;

  bool get isToday => sameDay(day.date, report.now);

  late final List<HourForecast> hours = hoursOf(report, day).toList();

  double _convert(double value) => switch (metric) {
    Metric.temperature => units.tempValue(value),
    Metric.wind => value * units.settings.wind.perMs,
    Metric.rain => value * units.settings.rain.perMm,
    Metric.visibility => value / 1000,
    Metric.pressure => value * units.settings.pressure.perHpa,
    Metric.uv || Metric.humidity => value,
  };

  double _raw(HourForecast hour) => switch (metric) {
    Metric.temperature => feelsLike ? hour.feelsLike : hour.temp,
    Metric.uv => hour.uvi,
    Metric.wind => hour.windSpeed,
    Metric.rain => hour.rainMm,
    Metric.humidity => hour.humidity,
    Metric.visibility => hour.visibility,
    Metric.pressure => hour.pressure,
  };

  List<DayPoint> _shown(List<DayPoint> points) => [
    for (final point in points) DayPoint(point.hour, _convert(point.value)),
  ];

  late final List<DayPoint> points = _shown(switch (metric) {
    Metric.temperature => temperaturePoints(report, day, feelsLike: feelsLike),
    // Kéo đường vẽ tới nửa đêm, lúc đó trời tối nên không đổi.
    Metric.uv => [
      ...uvPoints(report, day).points,
      DayPoint(24, uvPoints(report, day).points.last.value),
    ],
    Metric.rain => [
      for (final hour in hours) DayPoint(hour.time.hour + 0.0, hour.rainMm),
    ],
    _ => hourPoints(report, day, _raw),
  });

  /// Đường gió giật.
  late final List<DayPoint> second = metric == Metric.wind
      ? _shown(hourPoints(report, day, (hour) => hour.windGust))
      : const [];

  /// OpenWeather chỉ có từng giờ trong 48 giờ tới.
  bool get hasChart => points.length > 1;

  late final List<double> ticks = () {
    if (metric == Metric.humidity) return const [0.0, 25.0, 50.0, 75.0, 100.0];
    if (metric == Metric.uv) {
      final top = math.max(12.0, (day.uvi / 3).ceil() * 3.0);
      return [for (var tick = 0.0; tick <= top; tick += 3) tick];
    }
    if (!hasChart) return const [0.0, 1.0];
    final values = [
      for (final point in [...points, ...second]) point.value,
    ];
    final low = values.reduce(math.min), high = values.reduce(math.max);
    return switch (metric) {
      Metric.temperature => niceTicks(low - 0.5, high + 0.5, const [2, 4, 5]),
      Metric.pressure => niceTicks(low - 0.5, high + 0.5, const [2, 4, 5]),
      Metric.rain => niceTicks(
        0,
        math.max(high, 2 * units.settings.rain.perMm),
      ),
      Metric.visibility => niceTicks(0, math.max(high, 10)),
      _ => niceTicks(0, math.max(high, 8 * units.settings.wind.perMs)),
    };
  }();

  String tickText(double value) => switch (metric) {
    Metric.temperature => '${value.round()}°',
    Metric.humidity => '${value.round()}%',
    Metric.pressure => Units.whole(value),
    Metric.rain || Metric.visibility => Units.short(value),
    _ => '${value.round()}',
  };

  /// Giá trị kèm đơn vị, [value] đã đổi đơn vị.
  String text(double value) => switch (metric) {
    Metric.temperature => '${value.round()}°',
    Metric.uv => '${value.round()}  ${uvLevel(value)}',
    Metric.wind => '${value.round()} ${units.settings.wind.label}',
    Metric.rain => units.rain(value / units.settings.rain.perMm),
    Metric.humidity => '${value.round()}%',
    Metric.visibility => '${Units.short(value)} km',
    Metric.pressure => '${Units.whole(value)} ${units.settings.pressure.label}',
  };

  Iterable<double> get _values => points.map((point) => point.value);
  double get _low => _values.reduce(math.min);
  double get _high => _values.reduce(math.max);
  double get _average =>
      _values.fold(0.0, (sum, value) => sum + value) / points.length;

  /// Cả ngày gần như không đổi, chỉ cần ghi một số thay vì "14 đến 14".
  bool get _steady => tickText(_low) == tickText(_high);

  /// Số lớn và dòng nhỏ khi chưa chạm vào biểu đồ.
  ({String value, String note}) get headline {
    final range = tr('Trong ngày', 'Range');
    switch (metric) {
      case Metric.temperature:
        // Mức cao nhất và thấp nhất của ngày do OpenWeather tính sẵn, riêng
        // cảm nhận thì lấy từ đường vẽ.
        final highText = feelsLike ? tickText(_high) : units.temp(day.max);
        final lowText = feelsLike ? tickText(_low) : units.temp(day.min);
        return isToday
            ? (
                value: units.temp(feelsLike ? report.feelsLike : report.temp),
                note: tr('C:$highText  T:$lowText', 'H:$highText  L:$lowText'),
              )
            : (value: highText, note: '${tr('Thấp nhất', 'Low')} $lowText');
      case Metric.uv:
        final peak = points.reduce((a, b) => b.value > a.value ? b : a);
        return (
          value: text(isToday ? report.uvi : day.uvi),
          note: tr(
            'Cao nhất là ${day.uvi.round()}, lúc ${hourText(peak.hour.round())}',
            'Highest is ${day.uvi.round()}, at ${hourText(peak.hour.round())}',
          ),
        );
      case Metric.rain:
        return (
          value: units.rain(day.rainMm),
          note: tr(
            'Cả ngày, khả năng mưa ${percent(day.rainChance)}',
            'All day, ${percent(day.rainChance)} chance',
          ),
        );
      case Metric.wind:
        if (isToday) {
          return (
            value: units.wind(report.windSpeed),
            note: tr(
              'Giật ${units.wind(report.windGust)}, '
                  '${windBearing(report.windDegrees)}',
              'Gusts ${units.wind(report.windGust)}, '
                  '${windBearing(report.windDegrees)}',
            ),
          );
        }
      case Metric.humidity:
        if (isToday) {
          return (
            value: '${report.humidity}%',
            note:
                '${tr('Điểm sương:', 'Dew point:')} '
                '${units.temp(report.dewPoint)}',
          );
        }
      case Metric.visibility:
        if (isToday) {
          return (
            value: visibilityText(report.farthestView),
            note: visibilityNote(report.farthestView),
          );
        }
      case Metric.pressure:
        if (isToday) {
          return (
            value: text(_convert(report.pressure)),
            note: pressureTrendText(pressureTrend(report)),
          );
        }
    }
    if (!hasChart) return (value: '--', note: '');
    return switch (metric) {
      Metric.humidity || Metric.pressure => (
        value: text(_average),
        note: tr('Trung bình', 'Average'),
      ),
      _ => (
        value: _steady ? text(_high) : '${tickText(_low)}–${text(_high)}',
        note: range,
      ),
    };
  }

  /// Số lớn và dòng nhỏ ở một giờ đang chạm.
  ({String value, String note}) at(double hour, double value) {
    final time = tr(
      'Lúc ${hourText(hour.round() % 24)}',
      'At ${hourText(hour.round() % 24)}',
    );
    final near = hours
        .where((each) => each.time.hour == math.min(hour.round(), 23))
        .firstOrNull;
    final extra = near == null
        ? null
        : switch (metric) {
            Metric.temperature => near.condition.text,
            Metric.wind => tr(
              'giật ${units.wind(near.windGust)}, '
                  '${windBearing(near.windDegrees)}',
              'gusts ${units.wind(near.windGust)}, '
                  '${windBearing(near.windDegrees)}',
            ),
            Metric.rain => tr(
              'khả năng mưa ${percent(near.rainChance)}',
              '${percent(near.rainChance)} chance',
            ),
            Metric.humidity =>
              '${tr('điểm sương', 'dew point')} ${units.temp(near.dewPoint)}',
            _ => null,
          };
    return (value: text(value), note: extra == null ? time : '$time, $extra');
  }

  String get summary {
    if (metric == Metric.temperature) return dayNote(report, day, units);
    if (metric == Metric.uv) return uvAdvice(uvPoints(report, day).points);
    if (metric == Metric.rain) {
      if (day.rainMm < 0.1) {
        return tr('Ngày này không mưa.', 'No rain expected.');
      }
      final wet = hours.where((hour) => hour.rainMm >= 0.1).toList();
      final total = units.rain(day.rainMm);
      if (wet.isEmpty) {
        return tr(
          'Cả ngày mưa khoảng $total, chưa rõ lúc nào.',
          'About $total for the day, timing not known yet.',
        );
      }
      final most = wet.reduce((a, b) => b.rainMm > a.rainMm ? b : a);
      final hour = hourText(most.time.hour);
      return tr(
        'Cả ngày mưa khoảng $total, nhiều nhất lúc $hour.',
        'About $total for the day, heaviest around $hour.',
      );
    }
    if (!hasChart) return '';
    switch (metric) {
      case Metric.wind:
        final gust = second.map((point) => point.value).reduce(math.max);
        final from = windDirection(_mainDirection());
        final force = windForce(
          hours.map((hour) => hour.windSpeed).reduce(math.max),
        );
        final speed = _steady
            ? tr('khoảng ${text(_high)}', 'around ${text(_high)}')
            : tr(
                'từ ${tickText(_low)} đến ${text(_high)}',
                'from ${tickText(_low)} to ${text(_high)}',
              );
        return tr(
          'Gió $speed (cấp $force), chủ yếu từ hướng $from. Gió giật tới '
              '${text(gust)}.',
          'Wind $speed (force $force), mostly from the '
              '${from.toLowerCase()}. Gusts up to ${text(gust)}.',
        );
      case Metric.humidity:
        final dew = hours.map((hour) => hour.dewPoint);
        final low = units.temp(dew.reduce(math.min));
        final high = units.temp(dew.reduce(math.max));
        final range = low == high
            ? tr('khoảng $low', 'around $low')
            : tr('từ $low đến $high', '$low to $high');
        return tr(
          'Độ ẩm trung bình ${text(_average)}. Điểm sương $range.',
          'Average humidity is ${text(_average)}. The dew point is $range.',
        );
      case Metric.visibility:
        final low = _low * 1000;
        if (_steady) {
          return tr(
            'Tầm nhìn cả ngày khoảng ${text(_high)}. ${visibilityNote(low)}',
            'Visibility stays around ${text(_high)}. ${visibilityNote(low)}',
          );
        }
        return tr(
          'Tầm nhìn từ ${tickText(_low)} đến ${text(_high)}. Lúc kém nhất: '
              '${visibilityNote(low)}',
          'Visibility from ${tickText(_low)} to ${text(_high)}. At its worst: '
              '${visibilityNote(low)}',
        );
      case _:
        if (_steady) {
          return tr(
            'Áp suất cả ngày khoảng ${text(_average)}.',
            'Pressure stays around ${text(_average)}.',
          );
        }
        return tr(
          'Áp suất trung bình ${text(_average)}, thấp nhất ${tickText(_low)}, '
              'cao nhất ${tickText(_high)}.',
          'Average pressure is ${text(_average)}, from ${tickText(_low)} to '
              '${tickText(_high)}.',
        );
    }
  }

  double _mainDirection() {
    var x = 0.0, y = 0.0;
    for (final hour in hours) {
      final angle = hour.windDegrees * math.pi / 180;
      x += math.cos(angle) * hour.windSpeed;
      y += math.sin(angle) * hour.windSpeed;
    }
    return math.atan2(y, x) * 180 / math.pi % 360;
  }

  /// Con số đại diện để so hai ngày, null nếu thiếu số liệu.
  double? _dayValue(DateTime date) {
    final forecast = report.days
        .where((day) => sameDay(day.date, date))
        .firstOrNull;
    if (forecast != null) {
      if (metric == Metric.temperature) return _convert(forecast.max);
      if (metric == Metric.rain) return _convert(forecast.rainMm);
      if (metric == Metric.uv) return forecast.uvi;
    }
    final values = [
      for (final hour in report.allHours)
        if (sameDay(hour.time, date)) _convert(_raw(hour)),
    ];
    if (values.length < 20) return null;
    return switch (metric) {
      Metric.rain => values.reduce((a, b) => a + b),
      Metric.visibility => values.reduce(math.min),
      Metric.humidity ||
      Metric.pressure => values.reduce((a, b) => a + b) / values.length,
      _ => values.reduce(math.max),
    };
  }

  DayComparison? get comparison {
    if (metric == Metric.temperature && feelsLike) return null;
    final before = day.date.subtract(const Duration(days: 1));
    final value = _dayValue(day.date), other = _dayValue(before);
    if (value == null || other == null) return null;
    final what = switch (metric) {
      Metric.temperature => tr('Mức cao nhất', 'The high'),
      Metric.uv => tr('UV cao nhất', 'The peak UV index'),
      Metric.wind => tr('Gió mạnh nhất', 'The peak wind'),
      Metric.rain => tr('Lượng mưa', 'The total rainfall'),
      Metric.humidity => tr('Độ ẩm trung bình', 'The average humidity'),
      Metric.visibility => tr('Tầm nhìn thấp nhất', 'The lowest visibility'),
      Metric.pressure => tr('Áp suất trung bình', 'The average pressure'),
    };
    String short(double value) =>
        metric == Metric.uv ? '${value.round()}' : text(value);
    final same = short(value) == short(other);
    final names = isToday
        ? (tr('hôm nay', 'today'), tr('hôm qua', 'yesterday'))
        : (
            tr(_lower(weekday(day.date)), 'on ${weekday(day.date)}'),
            tr(_lower(weekday(before)), 'on ${weekday(before)}'),
          );
    final relation = same
        ? tr('bằng', 'is about the same as')
        : value > other
        ? tr('cao hơn', 'is higher than')
        : tr('thấp hơn', 'is lower than');
    // Áp suất chỉ chênh vài đơn vị, tính từ 0 thì hai thanh dài như nhau.
    final base = metric == Metric.pressure
        ? math.min(value, other) - 10 * units.settings.pressure.perHpa
        : math.min(0.0, math.min(value, other) - 5);
    final top = math.max(math.max(value, other) - base, 0.1);
    return DayComparison(
      text: '$what ${names.$1} $relation ${names.$2}.',
      names: isToday
          ? (tr('Hôm nay', 'Today'), tr('Hôm qua', 'Yesterday'))
          : (weekday(day.date), weekday(before)),
      values: (short(value), short(other)),
      parts: ((value - base) / top, (other - base) / top),
    );
  }

  static String _lower(String text) =>
      text[0].toLowerCase() + text.substring(1);
}

/// Các vạch chia tròn số, không quá 4 khoảng, phủ hết từ [low] đến [high].
List<double> niceTicks(
  double low,
  double high, [
  List<double> steps = const [1, 2, 5],
]) {
  final span = math.max(high - low, 0.01);
  var unit = math.pow(10, (math.log(span) / math.ln10).floor() - 1).toDouble();
  while (true) {
    for (final base in steps) {
      final step = base * unit;
      final from = (low / step).floor(), to = (high / step - 1e-9).ceil();
      if (to - from > 4) continue;
      return [for (var tick = from; tick <= to; tick++) tick * step];
    }
    unit *= 10;
  }
}

/// 1 là đang tăng, -1 là đang giảm, 0 là ổn định, so với 3 giờ tới.
int pressureTrend(WeatherReport report) {
  final from = report.now.subtract(const Duration(hours: 1));
  final next = report.allHours
      .where((hour) => hour.time.isAfter(from) && hour.pressure > 0)
      .take(4)
      .toList();
  if (next.length < 4) return 0;
  final change = next.last.pressure - next.first.pressure;
  return change.abs() < 1 ? 0 : change.sign.round();
}

String pressureTrendText(int trend) => switch (trend) {
  > 0 => tr('Đang tăng', 'Rising'),
  < 0 => tr('Đang giảm', 'Falling'),
  _ => tr('Đang ổn định', 'Steady'),
};
