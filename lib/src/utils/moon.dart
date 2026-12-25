import 'dart:math' as math;

/// Mặt trăng ở một thời điểm, tính theo các số hạng lớn nhất trong sách của
/// Jean Meeus. Sai số vài phần trăm độ, đủ để giờ mọc lặn đúng tới phút.
class MoonState {
  const MoonState._({
    required this.time,
    required this.phase,
    required this.lit,
    required this.distanceKm,
    required this.tilt,
    required this.nextFull,
  });

  factory MoonState.at(DateTime time) {
    final position = _Position(time);
    return MoonState._(
      time: time,
      phase: position.phase,
      lit: position.lit,
      distanceKm: position.distance,
      tilt: position.tilt,
      nextFull: _nextFull(time),
    );
  }

  final DateTime time;

  /// 0 và 1 là trăng non, 0,5 là trăng tròn.
  final double phase;

  /// Phần được chiếu sáng, từ 0 đến 1.
  final double lit;
  final double distanceKm;

  /// Góc nghiêng của phần sáng so với phương ngang, tính bằng radian.
  final double tilt;
  final DateTime nextFull;
}

double _rad(double degrees) => degrees * math.pi / 180;
double _wrap(double value, double size) =>
    value - (value / size).floor() * size;

// Hệ số của D, M, M', F rồi tới biên độ kinh độ và khoảng cách.
const _longitudeTerms = [
  (0, 0, 1, 0, 6288774, -20905355),
  (2, 0, -1, 0, 1274027, -3699111),
  (2, 0, 0, 0, 658314, -2955968),
  (0, 0, 2, 0, 213618, -569925),
  (0, 1, 0, 0, -185116, 48888),
  (0, 0, 0, 2, -114332, -3149),
  (2, 0, -2, 0, 58793, 246158),
  (2, -1, -1, 0, 57066, -152138),
  (2, 0, 1, 0, 53322, -170733),
  (2, -1, 0, 0, 45758, -204586),
  (0, 1, -1, 0, -40923, -129620),
  (1, 0, 0, 0, -34720, 108743),
  (0, 1, 1, 0, -30383, 104755),
  (2, 0, 0, -2, 15327, 10321),
  (0, 0, 1, 2, -12528, 0),
  (0, 0, 1, -2, 10980, 79661),
  (4, 0, -1, 0, 10675, -34782),
  (0, 0, 3, 0, 10034, -23210),
  (4, 0, -2, 0, 8548, -21636),
  (2, 1, -1, 0, -7888, 24208),
  (2, 1, 0, 0, -6766, 30824),
  (1, 0, -1, 0, -5163, -8379),
  (1, 1, 0, 0, 4987, -16675),
  (2, -1, 1, 0, 4036, -12831),
  (2, 0, 2, 0, 3994, -10445),
  (4, 0, 0, 0, 3861, -11650),
  (2, 0, -3, 0, 3665, 14403),
];

const _latitudeTerms = [
  (0, 0, 0, 1, 5128122),
  (0, 0, 1, 1, 280602),
  (0, 0, 1, -1, 277693),
  (2, 0, 0, -1, 173237),
  (2, 0, -1, 1, 55413),
  (2, 0, -1, -1, 46271),
  (2, 0, 0, 1, 32573),
  (0, 0, 2, 1, 17198),
  (2, 0, 1, -1, 9266),
  (0, 0, 2, -1, 8822),
  (2, -1, 0, -1, 8216),
  (2, 0, -2, -1, 4324),
  (2, 0, 1, 1, 4200),
];

class _Position {
  _Position(DateTime time) {
    days = time.millisecondsSinceEpoch / 86400000 + 2440587.5 - 2451545.0;
    // Giờ thiên văn chạy nhanh hơn đồng hồ khoảng 70 giây.
    final t = (days + 70 / 86400) / 36525;
    final d = _rad(297.8501921 + 445267.1114034 * t);
    final m = _rad(357.5291092 + 35999.0502909 * t);
    final n = _rad(134.9633964 + 477198.8675055 * t);
    final f = _rad(93.2720950 + 483202.0175233 * t);

    var longitude = 0.0, radius = 0.0, latitude = 0.0;
    for (final (a, b, c, e, l, r) in _longitudeTerms) {
      final angle = a * d + b * m + c * n + e * f;
      longitude += l * math.sin(angle);
      radius += r * math.cos(angle);
    }
    for (final (a, b, c, e, l) in _latitudeTerms) {
      latitude += l * math.sin(a * d + b * m + c * n + e * f);
    }
    final lambda = _rad(218.3164477 + 481267.88123421 * t + longitude / 1e6);
    final beta = _rad(latitude / 1e6);
    distance = 385000.56 + radius / 1000;

    final sun = _rad(
      280.46646 +
          36000.76983 * t +
          1.914602 * math.sin(m) +
          0.019993 * math.sin(2 * m) +
          0.000289 * math.sin(3 * m),
    );
    phase = _wrap((lambda - sun) / (2 * math.pi), 1);

    final elongation = math.acos(math.cos(beta) * math.cos(lambda - sun));
    const sunDistance = 149598000.0;
    final angle = math.atan2(
      sunDistance * math.sin(elongation),
      distance - sunDistance * math.cos(elongation),
    );
    lit = (1 + math.cos(angle)) / 2;

    final obliquity = _rad(23.4393 - 0.01300 * t);
    (double, double) equator(double lon, double lat) => (
      math.atan2(
        math.sin(lon) * math.cos(obliquity) -
            math.tan(lat) * math.sin(obliquity),
        math.cos(lon),
      ),
      math.asin(
        math.sin(lat) * math.cos(obliquity) +
            math.cos(lat) * math.sin(obliquity) * math.sin(lon),
      ),
    );
    final (ra, dec) = equator(lambda, beta);
    rightAscension = ra;
    declination = dec;
    final (sunRa, sunDec) = equator(sun, 0);
    // Góc từ hướng Bắc tới giữa mép sáng, ngược chiều kim đồng hồ.
    final limb = math.atan2(
      math.cos(sunDec) * math.sin(sunRa - ra),
      math.sin(sunDec) * math.cos(dec) -
          math.cos(sunDec) * math.sin(dec) * math.cos(sunRa - ra),
    );
    // Mép sáng nằm bên phải (tây) lúc trăng lên, bên trái lúc trăng xuống.
    tilt = phase <= 0.5
        ? _signed(-limb - math.pi / 2)
        : _signed(-limb + math.pi / 2);
  }

  static double _signed(double angle) =>
      _wrap(angle + math.pi, 2 * math.pi) - math.pi;

  late final double days;
  late final double phase;
  late final double lit;
  late final double distance;
  late final double tilt;
  late final double rightAscension;
  late final double declination;

  /// Độ cao so với chân trời, đã trừ khúc xạ và thị sai lúc mọc lặn.
  double height(double lat, double lon) {
    final sidereal = _rad(280.46061837 + 360.98564736629 * days + lon);
    final altitude = math.asin(
      math.sin(_rad(lat)) * math.sin(declination) +
          math.cos(_rad(lat)) *
              math.cos(declination) *
              math.cos(sidereal - rightAscension),
    );
    final parallax = math.asin(6378.14 / distance);
    return altitude - (0.7275 * parallax - _rad(0.5667));
  }
}

const _month = 29.530588853;

DateTime _after(DateTime time, double days) =>
    time.add(Duration(milliseconds: (days * 86400000).round()));

DateTime _nextFull(DateTime from) {
  var time = _after(from, _wrap(0.5 - _Position(from).phase, 1) * _month);
  for (var i = 0; i < 4; i++) {
    time = _after(time, (0.5 - _Position(time).phase) * _month);
  }
  // Vừa qua lúc tròn thì sai số làm phép tính quay lại lần này.
  return time.isAfter(from) ? time : _nextFull(_after(from, 2));
}

/// Ngày trong tháng âm lịch Việt Nam. Ngày có lúc trăng non, tính theo giờ
/// Hà Nội, là mùng 1.
int lunarDay(DateTime time) {
  DateTime dayInHanoi(DateTime time) {
    final local = time.toUtc().add(const Duration(hours: 7));
    return DateTime.utc(local.year, local.month, local.day);
  }

  final today = dayInHanoi(time);
  // Tính từ cuối ngày, để ngày trăng non luôn là mùng 1.
  final end = today.add(const Duration(hours: 17) - const Duration(seconds: 1));
  var start = _after(end, -_Position(end).phase * _month);
  for (var i = 0; i < 4; i++) {
    final phase = _Position(start).phase;
    start = _after(start, -(phase > 0.5 ? phase - 1 : phase) * _month);
  }
  if (start.isAfter(end)) start = _after(start, -_month);
  return today.difference(dayInHanoi(start)).inDays + 1;
}

/// Trăng mọc và lặn trong khoảng từ [start] đến [end]. Có ngày trăng không
/// mọc hoặc không lặn, khi đó là null.
({DateTime? rise, DateTime? set}) moonTimes(
  DateTime start,
  DateTime end,
  double lat,
  double lon,
) {
  const step = Duration(minutes: 12);
  DateTime? rise, set;
  var time = start;
  var before = _Position(time).height(lat, lon);
  while (time.isBefore(end)) {
    final next = time.add(step);
    final now = _Position(next).height(lat, lon);
    if ((before < 0) != (now < 0)) {
      final part = before / (before - now);
      final at = time.add(step * part);
      if (!at.isAfter(end)) {
        now > before ? rise ??= at : set ??= at;
      }
    }
    time = next;
    before = now;
  }
  return (rise: rise, set: set);
}

/// Trăng có đang ở trên chân trời hay không.
bool moonIsUp(DateTime time, double lat, double lon) =>
    _Position(time).height(lat, lon) > 0;
