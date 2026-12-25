import 'dart:math' as math;

import 'package:intl/intl.dart';

import '../data/user_data.dart';
import '../data/weather_models.dart';

/// Đổi số liệu sang đơn vị người dùng chọn và viết theo kiểu Việt Nam.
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

  static String _format(String pattern, double value) =>
      NumberFormat(pattern, 'vi').format(value);
}

String clockText(DateTime time) => DateFormat('HH:mm').format(time);

String percent(double chance) => '${(chance * 100).round()}%';

String _lowerFirst(String text) =>
    text.isEmpty ? text : text[0].toLowerCase() + text.substring(1);

const _weekdays = [
  'Thứ Hai',
  'Thứ Ba',
  'Thứ Tư',
  'Thứ Năm',
  'Thứ Sáu',
  'Thứ Bảy',
  'Chủ nhật',
];

String weekday(DateTime date) => _weekdays[date.weekday - 1];

String shortWeekday(DateTime date) =>
    date.weekday == DateTime.sunday ? 'CN' : 'T${date.weekday + 1}';

bool sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

String dayName(DateTime date, DateTime now) =>
    sameDay(date, now) ? 'Hôm nay' : weekday(date);

String longDate(DateTime date) =>
    '${weekday(date)}, ${date.day} tháng ${date.month}';

String _hourPhrase(DateTime time, DateTime now) =>
    sameDay(time, now) || time.hour == 0
    ? '${time.hour == 0 ? 24 : time.hour} giờ'
    : time.hour < 11
    ? '${time.hour} giờ sáng mai'
    : '${time.hour} giờ mai';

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
      ? '${current.text} suốt 24 giờ tới.'
      : '${current.text} đến ${_hourPhrase(change.time, now)}, '
            'sau đó ${_lowerFirst(change.condition.text)}.';
  if (current.isWet || (change?.condition.isWet ?? false)) return first;

  for (final hour in hours.skip(1)) {
    if (hour.condition.isWet && hour.rainChance >= 0.4) {
      return '$first Có thể mưa từ ${_hourPhrase(hour.time, now)}.';
    }
  }
  if ((now.hour >= 17 || now.hour < 5) && hours.isNotEmpty) {
    final night = hours.take(12).map((hour) => hour.temp).reduce(math.min);
    return '$first Đêm nay thấp nhất ${units.temp(night)}.';
  }
  return first;
}

String feelsLikeNote(WeatherReport report) {
  final difference = report.feelsLike - report.temp;
  if (difference >= 2) {
    return report.humidity >= 60
        ? 'Độ ẩm cao làm trời oi hơn nhiệt độ thực.'
        : 'Nóng hơn nhiệt độ thực.';
  }
  if (difference <= -2) {
    return report.windSpeed >= 3
        ? 'Gió làm trời lạnh hơn nhiệt độ thực.'
        : 'Lạnh hơn nhiệt độ thực.';
  }
  return 'Gần bằng nhiệt độ thực.';
}

String uvLevel(double uvi) => switch (uvi.round()) {
  <= 2 => 'Thấp',
  <= 5 => 'Trung bình',
  <= 7 => 'Cao',
  <= 10 => 'Rất cao',
  _ => 'Cực cao',
};

String airLevel(int level) =>
    const ['Tốt', 'Khá', 'Trung bình', 'Kém', 'Rất kém'][level.clamp(1, 5) - 1];

String airNote(AirQuality air) {
  final advice = switch (air.level) {
    1 => 'Không khí trong lành.',
    2 => 'Có thể hoạt động ngoài trời bình thường.',
    3 => 'Người có bệnh hô hấp nên hạn chế ở ngoài lâu.',
    4 => 'Nên đeo khẩu trang khi ra ngoài.',
    _ => 'Nên ở trong nhà và đóng cửa sổ.',
  };
  return 'Bụi mịn PM2.5 là ${Units.decimal(air.pm25)} µg/m³. $advice';
}

String visibilityText(double meters) => meters >= 1000
    ? '${Units.decimal(meters / 1000)} km'
    : '${(meters / 10).round() * 10} m';

String visibilityNote(double meters) => switch (meters) {
  >= 9000 => 'Nhìn xa rất rõ.',
  >= 5000 => 'Nhìn xa khá rõ.',
  >= 2000 => 'Hơi mờ, đi xe nên chú ý.',
  _ => 'Rất mờ, đi xe nên chậm lại.',
};

String windDirection(double degrees) => const [
  'Bắc',
  'Đông Bắc',
  'Đông',
  'Đông Nam',
  'Nam',
  'Tây Nam',
  'Tây',
  'Tây Bắc',
][(degrees / 45).round() % 8];

/// Cấp gió Beaufort, từ 0 đến 12.
int windForce(double metersPerSecond) {
  const limits = [
    0.3, 1.6, 3.4, 5.5, 8.0, 10.8, 13.9, 17.2, 20.8, 24.5, 28.5, 32.7, //
  ];
  final force = limits.indexWhere((limit) => metersPerSecond < limit);
  return force < 0 ? 12 : force;
}

String moonName(double phase) => switch (phase) {
  < 0.03 || > 0.97 => 'Trăng non',
  < 0.22 => 'Lưỡi liềm đầu tháng',
  < 0.28 => 'Nửa vầng đầu tháng',
  < 0.47 => 'Sắp đến rằm',
  <= 0.53 => 'Trăng tròn',
  < 0.6 => 'Vừa qua rằm',
  < 0.72 => 'Trăng khuyết dần',
  < 0.78 => 'Nửa vầng cuối tháng',
  _ => 'Lưỡi liềm cuối tháng',
};

/// Lúc dữ liệu được tải, thêm ngày nếu không phải hôm nay.
String fetchedText(DateTime fetchedAt) {
  final now = clock();
  final time = clockText(fetchedAt);
  return sameDay(fetchedAt, now)
      ? time
      : '$time ngày ${fetchedAt.day}/${fetchedAt.month}';
}

/// Đoạn chữ dưới biểu đồ nhiệt độ của một ngày.
String dayNote(WeatherReport report, DayForecast day, Units units) {
  final hottest = temperaturePoints(
    report,
    day,
  ).reduce((a, b) => b.value > a.value ? b : a);
  final parts = [
    hasMiddayHours(report, day)
        ? 'Nóng nhất khoảng ${hottest.hour.round()} giờ, '
              '${units.temp(day.max)}.'
        : 'Cao nhất ${units.temp(day.max)}, thấp nhất ${units.temp(day.min)}.',
    '${day.condition.text}.',
  ];
  if (day.rainChance >= 0.2) {
    final amount = day.rainMm >= 0.1
        ? ', khoảng ${units.rain(day.rainMm)}'
        : '';
    parts.add('Khả năng mưa ${percent(day.rainChance)}$amount.');
  }
  return parts.join(' ');
}

String uvAdvice(List<DayPoint> points) {
  final strong = points.where((point) => point.value >= 3).toList();
  if (strong.isEmpty) return 'Nắng không gắt, ra ngoài không cần che nhiều.';
  final from = strong.first.hour.floor();
  final to = math.min(strong.last.hour.ceil() + 1, 19);
  return 'Che nắng và bôi kem chống nắng từ $from giờ đến $to giờ. '
      'Chỉ số từ 3 trở lên là đã có thể hại da.';
}

/// Một điểm trên biểu đồ của ngày, [hour] từ 0 đến 24.
class DayPoint {
  const DayPoint(this.hour, this.value);
  final double hour;
  final double value;
}

Iterable<HourForecast> hoursOf(WeatherReport report, DayForecast day) =>
    report.hours.where((hour) => sameDay(hour.time, day.date));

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
  return [for (final hour in hours) DayPoint(hour, points[hour]!)];
}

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
