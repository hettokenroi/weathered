import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../data/weather_models.dart';
import '../theme.dart';
import '../utils/language.dart';
import '../utils/metrics.dart';
import '../utils/weather_text.dart';
import 'motion.dart';

Paint _stroke(Color color, double width) => Paint()
  ..color = color
  ..strokeWidth = width
  ..style = PaintingStyle.stroke
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;

const _faint = Color(0x6BFFFFFF);

/// Thang màu có chấm chỉ mức hiện tại, [value] từ 0 đến 1.
class LevelBar extends StatelessWidget {
  const LevelBar(this.value, {super.key});
  final double value;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 10,
    width: double.infinity,
    child: Reveal(
      builder: (context, t) =>
          CustomPaint(painter: _LevelPainter(value.clamp(0, 1) * t)),
    ),
  );
}

class _LevelPainter extends CustomPainter {
  const _LevelPainter(this.value);
  final double value;

  @override
  void paint(Canvas canvas, Size size) {
    final bar = Rect.fromLTWH(0, size.height / 2 - 3, size.width, 6);
    canvas.drawRRect(
      RRect.fromRectAndRadius(bar, const Radius.circular(3)),
      Paint()
        ..shader = const LinearGradient(
          colors: AppColors.levels,
          stops: AppColors.levelStops,
        ).createShader(bar),
    );
    _dot(canvas, Offset(5 + value * (size.width - 10), size.height / 2), 5, 2);
  }

  @override
  bool shouldRepaint(_LevelPainter old) => old.value != value;
}

void _dot(Canvas canvas, Offset at, double radius, double outline) {
  canvas.drawCircle(at, radius, Paint()..color = AppColors.textPrimary);
  canvas.drawCircle(
    at,
    radius - outline / 2,
    _stroke(AppColors.markOutline, outline),
  );
}

/// Khoảng nhiệt độ của một ngày trong khoảng của cả tuần.
class TemperatureRange extends StatelessWidget {
  const TemperatureRange({
    super.key,
    required this.min,
    required this.max,
    required this.weekMin,
    required this.weekMax,
    this.now,
    this.delay = 0,
  });

  final double min;
  final double max;
  final double weekMin;
  final double weekMax;
  final double? now;
  final double delay;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 8,
    child: Reveal(
      delay: delay,
      builder: (context, t) => CustomPaint(
        painter: _RangePainter(this, t),
        size: const Size(double.infinity, 8),
      ),
    ),
  );
}

class _RangePainter extends CustomPainter {
  const _RangePainter(this.data, this.t);
  final TemperatureRange data;

  /// Thanh mọc dần từ giữa ra hai đầu, từ 0 đến 1.
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final span = math.max(data.weekMax - data.weekMin, 0.1);
    double x(double value) =>
        ((value - data.weekMin) / span).clamp(0, 1) * size.width;
    RRect bar(double from, double to) => RRect.fromLTRBR(
      from,
      size.height / 2 - 2.5,
      to,
      size.height / 2 + 2.5,
      const Radius.circular(3),
    );
    canvas.drawRRect(bar(0, size.width), Paint()..color = AppColors.track);
    if (t == 0) return;
    final from = math.min(x(data.min), size.width - 6);
    final to = math.max(x(data.max), from + 6);
    final middle = (from + to) / 2, half = math.max((to - from) / 2 * t, 3);
    final range = bar(middle - half, middle + half);
    canvas.drawRRect(
      range,
      Paint()
        ..shader = LinearGradient(
          colors: [
            AppColors.temperature(data.min),
            AppColors.temperature(data.max),
          ],
        ).createShader(Rect.fromLTRB(from, 0, to, size.height)),
    );
    if (data.now case final now?) {
      final at = x(now).clamp(4.0, size.width - 4);
      _dot(canvas, Offset(at, size.height / 2), 4 * t, 1.5 * t);
    }
  }

  @override
  bool shouldRepaint(_RangePainter old) =>
      old.t != t ||
      old.data.min != data.min ||
      old.data.max != data.max ||
      old.data.now != data.now ||
      old.data.weekMin != data.weekMin ||
      old.data.weekMax != data.weekMax;
}

/// Đường đi của mặt trời trong ngày.
class SunArc extends StatelessWidget {
  const SunArc({
    super.key,
    required this.sunrise,
    required this.sunset,
    required this.now,
  });

  final DateTime sunrise;
  final DateTime sunset;
  final DateTime now;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 52,
    width: double.infinity,
    child: Reveal(
      milliseconds: 1300,
      builder: (context, t) => CustomPaint(
        painter: _SunPainter(_hour(sunrise), _hour(sunset), _hour(now) * t),
      ),
    ),
  );

  static double _hour(DateTime time) => time.hour + time.minute / 60;
}

class _SunPainter extends CustomPainter {
  const _SunPainter(this.sunrise, this.sunset, this.now);
  final double sunrise;
  final double sunset;
  final double now;

  @override
  void paint(Canvas canvas, Size size) {
    final noon = (sunrise + sunset) / 2;
    double height(double hour) => math.cos((hour - noon) / 12 * math.pi);
    Offset at(double hour) =>
        Offset(hour / 24 * size.width, 27 - 22 * height(hour));
    final path = Path();
    for (var hour = 0.0; hour <= 24; hour += 0.5) {
      final point = at(hour);
      hour == 0
          ? path.moveTo(point.dx, point.dy)
          : path.lineTo(point.dx, point.dy);
    }
    canvas.drawPath(path, _stroke(const Color(0x73FFFFFF), 3));
    // Đường chân trời cắt đúng lúc mọc và lúc lặn.
    final horizon = at(sunrise).dy;
    canvas.drawLine(
      Offset(0, horizon),
      Offset(size.width, horizon),
      _stroke(const Color(0x99FFFFFF), 1),
    );
    final up = now >= sunrise && now <= sunset;
    canvas.drawCircle(
      at(now),
      5,
      Paint()..color = up ? AppColors.sun : const Color(0xFFB8C2D6),
    );
    canvas.drawCircle(at(now), 5, _stroke(AppColors.markOutline, 1.5));
  }

  @override
  bool shouldRepaint(_SunPainter old) =>
      old.now != now || old.sunrise != sunrise || old.sunset != sunset;
}

class Compass extends StatelessWidget {
  const Compass({
    super.key,
    required this.degrees,
    required this.value,
    required this.unit,
  });

  /// Hướng gió thổi tới, 0 là từ hướng Bắc.
  final double degrees;
  final int value;
  final String unit;

  @override
  Widget build(BuildContext context) {
    Widget letter(Alignment alignment, String text) => Align(
      alignment: alignment,
      child: SizedBox.square(
        dimension: 16,
        child: FittedBox(child: Text(text, style: AppText.caption.secondary)),
      ),
    );
    final child = Stack(
      children: [
        letter(const Alignment(0, -1.02), tr('B', 'N')),
        letter(const Alignment(1.02, 0), tr('Đ', 'E')),
        letter(const Alignment(0, 1.02), tr('N', 'S')),
        letter(const Alignment(-1.02, 0), tr('T', 'W')),
        Center(
          child: SizedBox(
            width: 46,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                children: [
                  Text('$value', style: AppText.subtitle),
                  Text(unit, style: AppText.caption),
                ],
              ),
            ),
          ),
        ),
      ],
    );
    return SizedBox.square(
      dimension: 120,
      child: Reveal(
        milliseconds: 1400,
        builder: (context, t) => CustomPaint(
          painter: _CompassPainter(degrees - 110 * (1 - t)),
          child: child,
        ),
      ),
    );
  }
}

class _CompassPainter extends CustomPainter {
  const _CompassPainter(this.degrees);
  final double degrees;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final tick = _stroke(_faint, 1.4);
    for (var i = 0; i < 48; i++) {
      if (i % 12 == 0) continue;
      final angle = i * 7.5 * math.pi / 180;
      canvas.drawLine(
        center + Offset.fromDirection(angle, 52),
        center + Offset.fromDirection(angle, 58),
        tick,
      );
    }
    // Mũi tên chỉ hướng gió thổi đi.
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate((degrees + 90) * math.pi / 180);
    final line = _stroke(AppColors.textPrimary, 3);
    final fill = Paint()..color = AppColors.textPrimary;
    canvas.drawLine(const Offset(-40, 0), const Offset(-26, 0), line);
    canvas.drawLine(const Offset(26, 0), const Offset(35, 0), line);
    canvas.drawPath(
      Path()
        ..moveTo(46, 0)
        ..lineTo(33, 6.5)
        ..lineTo(33, -6.5)
        ..close(),
      fill,
    );
    canvas.drawCircle(const Offset(-42, 0), 4, fill);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CompassPainter old) => old.degrees != degrees;
}

class PressureDial extends StatelessWidget {
  const PressureDial({
    super.key,
    required this.hpa,
    required this.value,
    required this.unit,
    this.trend,
  });

  final double hpa;
  final String value;
  final String unit;

  /// Xem [pressureTrend], null khi chưa đủ số liệu.
  final int? trend;

  @override
  Widget build(BuildContext context) {
    final child = Stack(
      children: [
        Align(
          alignment: const Alignment(-0.52, 1),
          child: Text(tr('Thấp', 'Low'), style: AppText.caption.tertiary),
        ),
        Align(
          alignment: const Alignment(0.52, 1),
          child: Text(tr('Cao', 'High'), style: AppText.caption.tertiary),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Center(
            child: SizedBox(
              width: 62,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  children: [
                    if (trend case final trend?)
                      Text(
                        switch (trend) {
                          > 0 => '↑',
                          < 0 => '↓',
                          _ => '=',
                        },
                        semanticsLabel: pressureTrendText(trend),
                        style: AppText.button,
                      ),
                    Text(value, style: AppText.subtitle),
                    Text(unit, style: AppText.caption.secondary),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
    return SizedBox(
      width: 118,
      height: 104,
      child: Reveal(
        milliseconds: 1200,
        builder: (context, t) => CustomPaint(
          painter: _PressurePainter(970 + (hpa - 970) * t),
          // Vòng tròn không lớn thêm được, phóng chữ thì chữ đè lên nhau.
          child: MediaQuery.withNoTextScaling(child: child),
        ),
      ),
    );
  }
}

class _PressurePainter extends CustomPainter {
  const _PressurePainter(this.hpa);
  final double hpa;

  @override
  void paint(Canvas canvas, Size size) {
    const center = Offset(59, 52);
    // Áp suất thường gặp từ 970 đến 1050 hPa, 1010 nằm chính giữa.
    final mark = ((hpa - 970) / 80).clamp(0, 1) * 30;
    for (var i = 0; i <= 30; i++) {
      if ((i - mark).abs() < 0.8) continue;
      final angle = (-225 + i * 9) * math.pi / 180;
      canvas.drawLine(
        center + Offset.fromDirection(angle, 43),
        center + Offset.fromDirection(angle, 50),
        _stroke(_faint, 1.8),
      );
    }
    final angle = (-225 + mark * 9) * math.pi / 180;
    canvas.drawLine(
      center + Offset.fromDirection(angle, 37),
      center + Offset.fromDirection(angle, 49),
      _stroke(AppColors.textPrimary, 3.4),
    );
  }

  @override
  bool shouldRepaint(_PressurePainter old) => old.hpa != hpa;
}

/// Các nhãn dùng chung cho thẻ mặt trời.
({String title, String value, String note, bool isSunrise}) sunTexts(
  WeatherReport report,
) {
  final days = report.upcomingDays;
  final today = days.first;
  final sunrise = today.sunrise, sunset = today.sunset;
  if (sunrise == null || sunset == null) {
    return (
      title: tr('Mặt trời', 'Sun'),
      value: '--',
      note: '',
      isSunrise: true,
    );
  }
  final now = report.now;
  if (now.isAfter(sunrise) && now.isBefore(sunset)) {
    return (
      title: tr('Mặt trời lặn', 'Sunset'),
      value: clockText(sunset),
      note: '${tr('Mọc lúc', 'Sunrise at')} ${clockText(sunrise)}',
      isSunrise: false,
    );
  }
  final next = now.isBefore(sunrise) || days.length < 2
      ? sunrise
      : days[1].sunrise ?? sunrise;
  return (
    title: tr('Mặt trời mọc', 'Sunrise'),
    value: clockText(next),
    note: '${tr('Lặn lúc', 'Sunset at')} ${clockText(sunset)}',
    isSunrise: true,
  );
}
