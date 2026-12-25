import 'dart:math' as math;

import 'package:intl/intl.dart';

import '../data/user_data.dart';
import '../data/weather_models.dart';
import 'language.dart';

/// Đổi số liệu sang đơn vị người dùng chọn và viết theo tiếng đang dùng.
class Units {
  const Units(this.settings);

  final AppSettings settings;

  double tempValue(double celsius) =>
      settings.temp == TempUnit.celsius ? celsius : celsius * 9 / 5 + 32;

  String temp(double celsius) => '${tempValue(celsius).round()}°';

  int windValue(double metersPerSecond) =>
      (metersPerSecond * settings.wind.perMs).round();

  String wind(double metersPerSecond) =>
      '${windValue(metersPerSecond)} ${settings.wind.label}';

  String pressureValue(double hpa) =>
      _format('#,##0', hpa * settings.pressure.perHpa);

  String rain(double mm) {
    final value = mm * settings.rain.perMm;
    final pattern = settings.rain == RainUnit.mm ? '#,##0.#' : '0.##';
    return '${_format(pattern, value)} ${settings.rain.label}';
  }

  static String decimal(double value) => _format('#,##0.#', value);

  static String whole(double value) => _format('#,##0', value);

  /// Số nhỏ thì giữ phần lẻ, từ 10 trở lên thì làm tròn.
  static String short(double value) =>
      _format(value.abs() >= 10 ? '#,##0' : '0.##', value);

  static String _format(String pattern, double value) =>
      NumberFormat(pattern, language.name).format(value);
}

String clockText(DateTime time) => DateFormat('HH:mm').format(time);

String percent(double chance) => '${(chance * 100).round()}%';

String _lowerFirst(String text) =>
    text.isEmpty ? text : text[0].toLowerCase() + text.substring(1);

const _weekdays = [
  ('Thứ Hai', 'Monday'),
  ('Thứ Ba', 'Tuesday'),
  ('Thứ Tư', 'Wednesday'),
  ('Thứ Năm', 'Thursday'),
  ('Thứ Sáu', 'Friday'),
  ('Thứ Bảy', 'Saturday'),
  ('Chủ nhật', 'Sunday'),
];

String weekday(DateTime date) {
  final (vi, en) = _weekdays[date.weekday - 1];
  return tr(vi, en);
}

String shortWeekday(DateTime date) => tr(
  date.weekday == DateTime.sunday ? 'CN' : 'T${date.weekday + 1}',
  weekday(date).substring(0, 3),
);

const _months = [
  'January', 'February', 'March', 'April', 'May', 'June', //
  'July', 'August', 'September', 'October', 'November', 'December',
];

/// "8 giờ" hoặc "08:00".
String hourText(int hour) => tr('$hour giờ', '${'$hour'.padLeft(2, '0')}:00');

/// "C:31°  T:24°" hoặc "H:31°  L:24°".
String highLow(Units units, DayForecast day) {
  final high = units.temp(day.max), low = units.temp(day.min);
  return tr('C:$high  T:$low', 'H:$high  L:$low');
}

bool sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

String dayName(DateTime date, DateTime now) => sameDay(date, now)
    ? tr('Hôm nay', 'Today')
    : tr(weekday(date), shortWeekday(date));

String longDate(DateTime date) =>
    '${weekday(date)}, '
    '${tr('${date.day} tháng ${date.month}', '${_months[date.month - 1]} ${date.day}')}';

String _hourPhrase(DateTime time, DateTime now) {
  if (time.hour == 0) return tr('24 giờ', 'midnight');
  final hour = hourText(time.hour);
  if (sameDay(time, now)) return hour;
  return tr(time.hour < 11 ? '$hour sáng mai' : '$hour mai', '$hour tomorrow');
}

// Mây ít và nắng coi như cùng một kiểu trời, để câu tóm tắt không vụn.
SkyKind _group(Condition condition) =>
    condition.kind == SkyKind.partly ? SkyKind.clear : condition.kind;

/// Một hai câu nói trời sắp tới thế nào, đặt trên dải theo giờ.
String summary(WeatherReport report, Units units) {
  final now = report.now;
  final hours = report.upcomingHours.take(25).toList();
  final current = report.condition;
  final kind = _group(current);

  HourForecast? change;
  for (var i = 1; i < hours.length; i++) {
    final next = i + 1 < hours.length ? hours[i + 1] : hours[i];
    // Phải đổi ít nhất 2 giờ liền mới tính, tránh báo thay đổi thoáng qua.
    if (_group(hours[i].condition) != kind && _group(next.condition) != kind) {
      change = hours[i];
      break;
    }
  }

  final first = change == null
      ? tr(
          '${current.text} suốt 24 giờ tới.',
          '${current.text} for the next 24 hours.',
        )
      : tr(
          '${current.text} đến ${_hourPhrase(change.time, now)}, '
              'sau đó ${_lowerFirst(change.condition.text)}.',
          '${current.text} until ${_hourPhrase(change.time, now)}, '
              'then ${_lowerFirst(change.condition.text)}.',
        );
  if (current.isWet || (change?.condition.isWet ?? false)) {
    return '$first${_gustNote(hours, units)}';
  }

  for (final hour in hours.skip(1)) {
    if (hour.condition.isWet && hour.rainChance >= 0.4) {
      final from = _hourPhrase(hour.time, now);
      return '$first ${tr('Có thể mưa từ $from.', 'Rain possible from $from.')}'
          '${_gustNote(hours, units)}';
    }
  }
  if ((now.hour >= 17 || now.hour < 5) && hours.isNotEmpty) {
    final night = hours.take(12).map((hour) => hour.temp).reduce(math.min);
    final low = units.temp(night);
    return '$first ${tr('Đêm nay thấp nhất $low.', 'Low of $low tonight.')}'
        '${_gustNote(hours, units)}';
  }
  return '$first${_gustNote(hours, units)}';
}

/// Chỉ nhắc gió giật khi đủ mạnh để thấy khó chịu.
String _gustNote(List<HourForecast> hours, Units units) {
  if (hours.isEmpty) return '';
  final gust = hours.take(12).map((hour) => hour.windGust).reduce(math.max);
  if (gust < 7) return '';
  final wind = units.wind(gust);
  return ' ${tr('Gió giật tới $wind.', 'Wind gusts up to $wind.')}';
}

String feelsLikeNote(WeatherReport report) {
  final difference = report.feelsLike - report.temp;
  if (difference >= 2) {
    return report.humidity >= 60
        ? tr(
            'Độ ẩm cao làm trời oi hơn nhiệt độ thực.',
            'Humidity makes it feel warmer than it is.',
          )
        : tr('Nóng hơn nhiệt độ thực.', 'Feels warmer than it is.');
  }
  if (difference <= -2) {
    return report.windSpeed >= 3
        ? tr(
            'Gió làm trời lạnh hơn nhiệt độ thực.',
            'Wind makes it feel colder than it is.',
          )
        : tr('Lạnh hơn nhiệt độ thực.', 'Feels colder than it is.');
  }
  return tr('Gần bằng nhiệt độ thực.', 'Close to the actual temperature.');
}

String uvLevel(double uvi) => switch (uvi.round()) {
  <= 2 => tr('Thấp', 'Low'),
  <= 5 => tr('Trung bình', 'Moderate'),
  <= 7 => tr('Cao', 'High'),
  <= 10 => tr('Rất cao', 'Very high'),
  _ => tr('Cực cao', 'Extreme'),
};

String airLevel(int level) => switch (level) {
  <= 1 => tr('Tốt', 'Good'),
  2 => tr('Khá', 'Fair'),
  3 => tr('Trung bình', 'Moderate'),
  4 => tr('Kém', 'Poor'),
  _ => tr('Rất kém', 'Very poor'),
};

String airNote(AirQuality air) {
  final advice = switch (air.level) {
    1 => tr('Không khí trong lành.', 'The air is clean.'),
    2 => tr(
      'Có thể hoạt động ngoài trời bình thường.',
      'Fine for outdoor activities.',
    ),
    3 => tr(
      'Người có bệnh hô hấp nên hạn chế ở ngoài lâu.',
      'People with breathing problems should limit time outside.',
    ),
    4 => tr(
      'Nên đeo khẩu trang khi ra ngoài.',
      'Consider a mask when you go out.',
    ),
    _ => tr(
      'Nên ở trong nhà và đóng cửa sổ.',
      'Better to stay in and keep windows closed.',
    ),
  };
  final pm25 = '${Units.decimal(air.pm25)} µg/m³';
  return '${tr('Bụi mịn PM2.5 là $pm25.', 'PM2.5 is $pm25.')} $advice';
}

String visibilityText(double meters) => meters >= 1000
    ? '${Units.decimal(meters / 1000)} km'
    : '${(meters / 10).round() * 10} m';

String visibilityNote(double meters) => switch (meters) {
  >= 9000 => tr('Nhìn xa rất rõ.', 'Perfectly clear view.'),
  >= 5000 => tr('Nhìn xa khá rõ.', 'Fairly clear view.'),
  >= 2000 => tr('Hơi mờ, đi xe nên chú ý.', 'A bit hazy. Drive with care.'),
  _ => tr('Rất mờ, đi xe nên chậm lại.', 'Very hazy. Slow down when driving.'),
};

const _directions = [
  ('Bắc', 'North'),
  ('Đông Bắc', 'Northeast'),
  ('Đông', 'East'),
  ('Đông Nam', 'Southeast'),
  ('Nam', 'South'),
  ('Tây Nam', 'Southwest'),
  ('Tây', 'West'),
  ('Tây Bắc', 'Northwest'),
];

String windDirection(double degrees) {
  final (vi, en) = _directions[(degrees / 45).round() % 8];
  return tr(vi, en);
}

/// "306° TB" hoặc "306° NW".
String windBearing(double degrees) {
  const short = [
    ('B', 'N'), ('ĐB', 'NE'), ('Đ', 'E'), ('ĐN', 'SE'), //
    ('N', 'S'), ('TN', 'SW'), ('T', 'W'), ('TB', 'NW'),
  ];
  final (vi, en) = short[(degrees / 45).round() % 8];
  return '${degrees.round() % 360}° ${tr(vi, en)}';
}

/// Cấp gió Beaufort, từ 0 đến 12.
int windForce(double metersPerSecond) {
  const limits = [
    0.3, 1.6, 3.4, 5.5, 8.0, 10.8, 13.9, 17.2, 20.8, 24.5, 28.5, 32.7, //
  ];
  final force = limits.indexWhere((limit) => metersPerSecond < limit);
  return force < 0 ? 12 : force;
}

String moonName(double phase) => switch (phase) {
  < 0.03 || > 0.97 => tr('Trăng non', 'New moon'),
  < 0.22 => tr('Lưỡi liềm đầu tháng', 'Waxing crescent'),
  < 0.28 => tr('Nửa vầng đầu tháng', 'First quarter'),
  < 0.47 => tr('Sắp đến rằm', 'Waxing gibbous'),
  <= 0.53 => tr('Trăng tròn', 'Full moon'),
  < 0.6 => tr('Vừa qua rằm', 'Waning gibbous'),
  < 0.72 => tr('Trăng khuyết dần', 'Waning gibbous'),
  < 0.78 => tr('Nửa vầng cuối tháng', 'Last quarter'),
  _ => tr('Lưỡi liềm cuối tháng', 'Waning crescent'),
};

/// "26/12" hoặc "Dec 26".
String shortDate(DateTime date) => tr(
  '${date.day}/${date.month}',
  '${_months[date.month - 1].substring(0, 3)} ${date.day}',
);

/// "Tháng 12, 2026" hoặc "December 2026".
String monthName(DateTime date) => tr(
  'Tháng ${date.month}, ${date.year}',
  '${_months[date.month - 1]} ${date.year}',
);

/// Lúc dữ liệu được tải, thêm ngày nếu không phải hôm nay.
String fetchedText(DateTime fetchedAt) {
  final now = clock();
  final time = clockText(fetchedAt);
  if (sameDay(fetchedAt, now)) return time;
  final month = _months[fetchedAt.month - 1].substring(0, 3);
  return tr(
    '$time ngày ${fetchedAt.day}/${fetchedAt.month}',
    '$time on $month ${fetchedAt.day}',
  );
}

/// Đoạn chữ dưới biểu đồ nhiệt độ của một ngày.
String dayNote(WeatherReport report, DayForecast day, Units units) {
  final hottest = temperaturePoints(
    report,
    day,
  ).reduce((a, b) => b.value > a.value ? b : a);
  final high = units.temp(day.max), low = units.temp(day.min);
  final hour = hourText(hottest.hour.round());
  final parts = [
    hasMiddayHours(report, day)
        ? tr(
            'Nóng nhất khoảng $hour, $high.',
            'Warmest around $hour, at $high.',
          )
        : tr('Cao nhất $high, thấp nhất $low.', 'High of $high, low of $low.'),
    '${day.condition.text}.',
  ];
  if (day.rainChance >= 0.2) {
    final amount = day.rainMm >= 0.1
        ? '${tr(', khoảng', ', about')} ${units.rain(day.rainMm)}'
        : '';
    final chance = percent(day.rainChance);
    parts.add(
      tr('Khả năng mưa $chance$amount.', '$chance chance of rain$amount.'),
    );
  }
  return parts.join(' ');
}

/// Khoảng giờ có UV từ 3 trở lên, lúc cần che nắng.
({int from, int to})? strongSun(List<DayPoint> points) {
  final strong = points.where((point) => point.value.round() >= 3).toList();
  if (strong.isEmpty) return null;
  return (
    from: strong.first.hour.floor(),
    to: math.min(strong.last.hour.ceil() + 1, 19),
  );
}

/// Câu ngắn dưới ô UV.
String uvNote(WeatherReport report) {
  final sun = strongSun(uvPoints(report, report.today).points);
  if (sun == null) return tr('Cả ngày không gắt.', 'Low all day.');
  if (report.now.hour >= sun.to) {
    return tr('Thấp đến hết ngày.', 'Low for the rest of the day.');
  }
  return tr(
    'Che nắng từ ${sun.from} đến ${sun.to} giờ.',
    'Use sun protection ${hourText(sun.from)}–${hourText(sun.to)}.',
  );
}

String uvAdvice(List<DayPoint> points) {
  final sun = strongSun(points);
  if (sun == null) {
    return tr(
      'Nắng không gắt, ra ngoài không cần che nhiều.',
      'The sun is mild. No extra protection needed.',
    );
  }
  final from = hourText(sun.from);
  final to = hourText(sun.to);
  return tr(
    'Che nắng và bôi kem chống nắng từ $from đến $to. '
        'Chỉ số từ 3 trở lên là đã có thể hại da.',
    'Cover up and wear sunscreen from $from to $to. '
        'An index of 3 or more can already harm your skin.',
  );
}

/// Một điểm trên biểu đồ của ngày, [hour] từ 0 đến 24.
class DayPoint {
  const DayPoint(this.hour, this.value);
  final double hour;
  final double value;
}

Iterable<HourForecast> hoursOf(WeatherReport report, DayForecast day) =>
    report.allHours.where((hour) => sameDay(hour.time, day.date));

/// Có đủ số liệu từng giờ quanh trưa, lúc trời nóng nhất hay không.
bool hasMiddayHours(WeatherReport report, DayForecast day) =>
    hoursOf(
      report,
      day,
    ).where((hour) => hour.time.hour >= 10 && hour.time.hour <= 16).length ==
    7;

/// Nhiệt độ trong ngày. OpenWeather cho từng giờ trong 48 giờ tới, các giờ
/// còn lại lấy từ bốn mốc sáng, trưa, chiều, tối.
List<DayPoint> temperaturePoints(
  WeatherReport report,
  DayForecast day, {
  bool feelsLike = false,
}) {
  final points = {
    for (final hour in hoursOf(report, day))
      hour.time.hour.toDouble(): feelsLike ? hour.feelsLike : hour.temp,
  };
  final parts = feelsLike ? day.feelsLikeParts : day.parts;
  final index = report.days.indexOf(day);
  final midnight = index > 0
      ? (feelsLike
            ? report.days[index - 1].feelsLikeParts
            : report.days[index - 1].parts)[24]!
      : null;
  final known = points.keys.toList();
  void add(double hour, double value) {
    if (known.every((other) => (other - hour).abs() > 2)) points[hour] = value;
  }

  if (midnight != null) add(0, midnight);
  parts.forEach((hour, value) => add(hour.toDouble(), value));

  // Bốn mốc thường không trúng lúc nóng nhất. Thêm mức cao nhất của ngày vào
  // đầu giờ chiều để biểu đồ khớp với con số ở trên.
  if (!feelsLike && !hasMiddayHours(report, day)) {
    final peak = points.values.reduce(math.max);
    if (day.max - peak > 0.4) {
      for (final hour in const [15.0, 13.5]) {
        if (known.any((other) => (other - hour).abs() <= 1)) continue;
        points[hour] = day.max;
        break;
      }
    }
  }
  final hours = points.keys.toList()..sort();
  final list = [for (final hour in hours) DayPoint(hour, points[hour]!)];
  if (!report.hasMore) return list;
  return _untilMidnight(
    feelsLike ? list : _fitDay(list, report, day),
    report,
    day,
    (hour) => feelsLike ? hour.feelsLike : hour.temp,
  );
}

/// Giờ bù lấy từ nguồn khác nên đỉnh có thể lệch vài độ so với con số cao
/// nhất của ngày. Kéo giãn phần đó cho khớp, giữ nguyên các giờ đã biết.
List<DayPoint> _fitDay(
  List<DayPoint> points,
  WeatherReport report,
  DayForecast day,
) {
  final known = {
    for (final hour in hoursOf(report, day))
      if (hour.measured) hour.time.hour.toDouble(): hour.temp,
  };
  final peak = points.reduce((a, b) => b.value > a.value ? b : a);
  final floor = points.reduce((a, b) => b.value < a.value ? b : a);
  if (known.isEmpty && peak.value - floor.value > 1) {
    final scale = (day.max - day.min) / (peak.value - floor.value);
    return [
      for (final point in points)
        DayPoint(point.hour, day.min + (point.value - floor.value) * scale),
    ];
  }
  if (known.isEmpty || known.containsKey(peak.hour)) return points;
  final base = known.values.reduce(math.max);
  if (peak.value - base < 1 || day.max <= base) return points;
  final scale = ((day.max - base) / (peak.value - base)).clamp(0.5, 2.0);
  return [
    for (final point in points)
      known.containsKey(point.hour) || point.value <= base
          ? point
          : DayPoint(point.hour, base + (point.value - base) * scale),
  ];
}

/// Thêm điểm 24 giờ để đường vẽ chạm mép phải.
List<DayPoint> _untilMidnight(
  List<DayPoint> points,
  WeatherReport report,
  DayForecast day,
  double Function(HourForecast hour) value,
) {
  if (points.isEmpty || points.last.hour != 23) return points;
  final end = day.date.add(const Duration(days: 1));
  final next = report.allHours.where((hour) => hour.time == end).firstOrNull;
  return [
    ...points,
    // Ngày xa đã được kéo giãn nên chỉ lấy độ chênh giữa hai giờ.
    if (next != null)
      DayPoint(
        24,
        points.last.value + value(next) - value(hoursOf(report, day).last),
      ),
  ];
}

/// Một đại lượng theo từng giờ trong ngày, rỗng nếu chưa có số liệu.
List<DayPoint> hourPoints(
  WeatherReport report,
  DayForecast day,
  double Function(HourForecast hour) value,
) => _untilMidnight(
  [
    for (final hour in hoursOf(report, day))
      DayPoint(hour.time.hour.toDouble(), value(hour)),
  ],
  report,
  day,
  value,
);

/// Chỉ số UV trong ngày. Giờ nào API không cho thì ước tính theo độ cao mặt
/// trời, đỉnh bằng mức cao nhất của ngày. [estimated] cho biết có ước tính.
({List<DayPoint> points, bool estimated}) uvPoints(
  WeatherReport report,
  DayForecast day,
) {
  final known = {for (final hour in hoursOf(report, day)) hour.time.hour: hour};
  final sunrise = day.sunrise, sunset = day.sunset;
  double hourOf(DateTime time) => time.hour + time.minute / 60;
  var estimated = false;

  double estimate(int hour) {
    if (sunrise == null || sunset == null) return 0;
    final from = hourOf(sunrise), to = hourOf(sunset);
    if (hour <= from || hour >= to) return 0;
    final height = math.sin((hour - from) / (to - from) * math.pi);
    return day.uvi * math.pow(height, 2.4);
  }

  final points = [
    for (var hour = 0; hour < 24; hour++)
      () {
        final value = known[hour]?.uvi;
        if (value != null) return DayPoint(hour.toDouble(), value);
        final guess = estimate(hour);
        if (guess > 0.5) estimated = true;
        return DayPoint(hour.toDouble(), guess);
      }(),
  ];
  return (points: points, estimated: estimated);
}
