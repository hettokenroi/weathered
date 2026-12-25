import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../data/weather_models.dart';

/// Các kiểu nền trời trong bản thiết kế.
enum SkyLook {
  sunny([Color(0xFF1B5DAE), Color(0xFF3581CE), Color(0xFF5B9FDD)]),
  cloudy([Color(0xFF3A506E), Color(0xFF506A8B), Color(0xFF6A86A6)]),
  rain([Color(0xFF26344D), Color(0xFF3C4D6C), Color(0xFF56678A)]),
  dawn([Color(0xFF24407A), Color(0xFF4E629B), Color(0xFF94707F)]),
  night([Color(0xFF0B1230), Color(0xFF1B2450), Color(0xFF3A406F)]),
  cloudyNight([Color(0xFF1A2338), Color(0xFF242F47), Color(0xFF2E3B57)]);

  const SkyLook(this.colors);
  final List<Color> colors;

  LinearGradient get gradient => LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: colors,
  );

  static SkyLook of(WeatherReport report) {
    final now = report.now;
    final day = report.today;
    final kind = report.condition.kind;
    final sunrise = day.sunrise, sunset = day.sunset;
    var dark = report.condition.isNight;
    var glow = false;
    if (sunrise != null && sunset != null && sameDate(day.date, now)) {
      // Trời còn sáng một lúc trước khi mặt trời mọc và sau khi lặn.
      dark =
          now.isBefore(sunrise.subtract(const Duration(minutes: 30))) ||
          now.isAfter(sunset.add(const Duration(minutes: 40)));
      glow =
          !dark &&
          (now.isBefore(sunrise.add(const Duration(minutes: 30))) ||
              now.isAfter(sunset.subtract(const Duration(minutes: 15))));
    }
    return switch (kind) {
      SkyKind.clear || SkyKind.partly =>
        dark
            ? night
            : glow
            ? dawn
            : sunny,
      SkyKind.cloudy || SkyKind.fog => dark ? cloudyNight : cloudy,
      _ => dark ? cloudyNight : rain,
    };
  }

  static bool sameDate(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}

enum _Fall { none, rain, snow }

/// Nền trời phủ kín màn hình, có mưa hoặc tuyết rơi khi cần.
class SkyBackground extends StatelessWidget {
  const SkyBackground({super.key, required this.look, this.condition});

  SkyBackground.of(WeatherReport report, {super.key})
    : look = SkyLook.of(report),
      condition = report.condition;

  final SkyLook look;
  final Condition? condition;

  @override
  Widget build(BuildContext context) {
    final fall = switch (condition?.kind) {
      SkyKind.rain || SkyKind.storm => _Fall.rain,
      SkyKind.snow => _Fall.snow,
      _ => _Fall.none,
    };
    return DecoratedBox(
      decoration: BoxDecoration(gradient: look.gradient),
      child: Stack(
        fit: StackFit.expand,
        children: [
          RepaintBoundary(child: CustomPaint(painter: _SkyPainter(look))),
          if (fall != _Fall.none)
            RepaintBoundary(child: _Falling(snow: fall == _Fall.snow)),
        ],
      ),
    );
  }
}

class _SkyPainter extends CustomPainter {
  const _SkyPainter(this.look);
  final SkyLook look;

  @override
  void paint(Canvas canvas, Size size) {
    // Bản thiết kế rộng 393, cao 852.
    void glow(double x, double y, double w, double h, Color color) {
      // Dời theo tâm để màn hình rộng không bị lệch sang trái.
      final scaled = Rect.fromCenter(
        center: Offset((x + w / 2) * size.width / 393, y + h / 2),
        width: w * 1.5,
        height: h * 1.7,
      );
      canvas.save();
      canvas.translate(scaled.center.dx, scaled.center.dy);
      canvas.scale(1, scaled.height / scaled.width);
      final radius = scaled.width / 2;
      canvas.drawCircle(
        Offset.zero,
        radius,
        Paint()
          ..shader = RadialGradient(
            colors: [
              color,
              color.withValues(alpha: color.a * 0.55),
              color.withValues(alpha: 0),
            ],
            stops: const [0, 0.45, 1],
          ).createShader(Rect.fromCircle(center: Offset.zero, radius: radius)),
      );
      canvas.restore();
    }

    void clouds(Color color) {
      glow(-120, 40, 330, 130, color);
      glow(170, 120, 340, 150, color.withValues(alpha: color.a * 0.8));
    }

    switch (look) {
      case SkyLook.sunny:
        glow(262, 40, 240, 220, const Color(0x8CFFE9A8));
        final sun = Offset(size.width * 382 / 393, 148);
        canvas.drawCircle(
          sun,
          62,
          Paint()
            ..shader = const RadialGradient(
              colors: [Color(0xF2FFF3CC), Color(0xF2FFF3CC), Color(0x00FFF3CC)],
              stops: [0, 0.68, 1],
            ).createShader(Rect.fromCircle(center: sun, radius: 62)),
        );
      case SkyLook.cloudy:
        clouds(const Color(0x4DD3DEEC));
      case SkyLook.rain:
        clouds(const Color(0x479DB0CF));
      case SkyLook.dawn:
        glow(30, size.height * 0.73, 340, 240, const Color(0x57FFC98A));
      case SkyLook.night:
        _stars(canvas, size);
        clouds(const Color(0x297C89C4));
      case SkyLook.cloudyNight:
        clouds(const Color(0x3D8B9BBD));
    }
  }

  void _stars(Canvas canvas, Size size) {
    final random = math.Random(7);
    final count = (size.width / 393 * 60).round();
    for (var i = 0; i < count; i++) {
      canvas.drawCircle(
        Offset(random.nextDouble() * size.width, random.nextDouble() * 420),
        0.6 + random.nextDouble() * 0.9,
        Paint()
          ..color = Colors.white.withValues(
            alpha: 0.35 + random.nextDouble() * 0.5,
          ),
      );
    }
  }

  @override
  bool shouldRepaint(_SkyPainter old) => old.look != look;
}

class _Falling extends StatefulWidget {
  const _Falling({required this.snow});
  final bool snow;

  @override
  State<_Falling> createState() => _FallingState();
}

class _FallingState extends State<_Falling>
    with SingleTickerProviderStateMixin {
  final _seconds = ValueNotifier<double>(0);
  late final Ticker _ticker = createTicker(
    (elapsed) => _seconds.value = elapsed.inMicroseconds / 1e6,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Tắt chuyển động khi người dùng chọn giảm hiệu ứng trong máy.
    final still = MediaQuery.disableAnimationsOf(context);
    if (still && _ticker.isActive) _ticker.stop();
    if (!still && !_ticker.isActive) _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _seconds.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _FallPainter(_seconds, snow: widget.snow));
}

class _FallPainter extends CustomPainter {
  _FallPainter(this.seconds, {required this.snow}) : super(repaint: seconds);

  static const _rainColor = Color(0x42DCEBFF);

  final ValueNotifier<double> seconds;
  final bool snow;

  @override
  void paint(Canvas canvas, Size size) {
    final random = math.Random(11);
    final count = (size.width * size.height / 393 / 852 * (snow ? 70 : 100))
        .round()
        .clamp(0, 260);
    final paint = Paint()
      ..color = const Color(0xB3FFFFFF)
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;
    final height = size.height + 40;
    for (var i = 0; i < count; i++) {
      final x = random.nextDouble() * (size.width + 40);
      final start = random.nextDouble() * height;
      final depth = random.nextDouble();
      if (snow) {
        final y = (start + seconds.value * (30 + depth * 40)) % height - 20;
        final sway = math.sin(seconds.value * 0.8 + i) * 8;
        canvas.drawCircle(Offset(x + sway, y), 1 + depth * 1.6, paint);
      } else {
        final y = (start + seconds.value * (420 + depth * 260)) % height - 20;
        final length = 10 + depth * 10;
        // Mưa nhạt dần xuống dưới để không rối chữ trong các thẻ.
        final fade = 1 - 0.75 * ((y / size.height - 0.12) / 0.25).clamp(0, 1);
        paint.color = _rainColor.withValues(alpha: _rainColor.a * fade);
        // Hạt mưa nghiêng theo gió nên lệch dần sang trái khi rơi.
        final dx = x - (y / height) * 60 + 30;
        canvas.drawLine(
          Offset(dx, y),
          Offset(dx - length * 0.25, y + length),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_FallPainter old) => old.snow != snow;
}
