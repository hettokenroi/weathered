import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../data/user_data.dart';
import '../data/weather_models.dart';
import '../utils/moon.dart';
import 'moon_view.dart';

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

@immutable
class SkyScene {
  const SkyScene(this.look, {this.kind, this.moonPhase, this.moonTilt = 0});
  static const waiting = SkyScene(SkyLook.cloudyNight);

  factory SkyScene.of(WeatherReport report, Place place) {
    final look = SkyLook.of(report);
    final dark = look == SkyLook.night || look == SkyLook.cloudyNight;
    final now = clock();
    final open = switch (report.condition.kind) {
      SkyKind.clear || SkyKind.partly || SkyKind.cloudy => true,
      _ => false,
    };
    if (!dark || !open || !moonIsUp(now, place.lat, place.lon)) {
      return SkyScene(look, kind: report.condition.kind);
    }
    final moon = MoonState.at(now);
    return SkyScene(
      look,
      kind: report.condition.kind,
      moonPhase: (moon.phase * 100).round() / 100,
      moonTilt: (moon.tilt * 10).round() / 10,
    );
  }

  final SkyLook look;
  final SkyKind? kind;
  final double? moonPhase;
  final double moonTilt;

  @override
  bool operator ==(Object other) =>
      other is SkyScene &&
      other.look == look &&
      other.kind == kind &&
      other.moonPhase == moonPhase &&
      other.moonTilt == moonTilt;

  @override
  int get hashCode => Object.hash(look, kind, moonPhase, moonTilt);
}

class SkyScroll extends ChangeNotifier {
  final _pages = <String, double>{};

  double of(Place? place) => _pages[place?.key] ?? 0;

  void set(Place place, double value) {
    if (of(place) == value) return;
    _pages[place.key] = value;
    notifyListeners();
  }

  void forget(Place place) => _pages.remove(place.key);
}

class SharedSky extends InheritedWidget {
  const SharedSky({super.key, required this.scroll, required super.child});
  final SkyScroll scroll;

  static SharedSky? of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<SharedSky>();

  @override
  bool updateShouldNotify(SharedSky old) => false;
}

class PageSky extends StatelessWidget {
  const PageSky(this.scene, {super.key, this.scroll, this.place});
  final SkyScene scene;
  final SkyScroll? scroll;
  final Place? place;

  @override
  Widget build(BuildContext context) => SharedSky.of(context) != null
      ? const SizedBox.shrink()
      : SkyBackground(scene, scroll: scroll, place: place);
}

class SkyBackground extends StatefulWidget {
  const SkyBackground(
    this.scene, {
    super.key,
    this.compact = false,
    this.scroll,
    this.place,
  });

  final SkyScene scene;
  final SkyScroll? scroll;
  final Place? place;
  final bool compact;

  @override
  State<SkyBackground> createState() => _SkyBackgroundState();
}

class _SkyBackgroundState extends State<SkyBackground>
    with SingleTickerProviderStateMixin {
  final _seconds = ValueNotifier<double>(40);
  late final Ticker _ticker = createTicker((_) {
    final now =
        40 +
        SchedulerBinding.instance.currentFrameTimeStamp.inMicroseconds / 1e6;
    final falling = switch (widget.scene.kind) {
      SkyKind.rain || SkyKind.storm || SkyKind.snow => true,
      _ => false,
    };
    if (falling || (now - _seconds.value).abs() > 0.03) _seconds.value = now;
  });

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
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
  Widget build(BuildContext context) {
    final SkyBackground(:scene, :compact, :scroll, :place) = widget;
    final top = MediaQuery.paddingOf(context).top;
    return DecoratedBox(
      decoration: BoxDecoration(gradient: scene.look.gradient),
      child: ExcludeSemantics(
        child: Stack(
          fit: StackFit.expand,
          children: [
            RepaintBoundary(
              child: CustomPaint(
                painter: _GlowPainter(scene.look, compact, scroll, place),
              ),
            ),
            RepaintBoundary(
              child: CustomPaint(
                painter: _FarPainter(
                  _seconds,
                  scene.look,
                  compact,
                  scroll,
                  place,
                ),
              ),
            ),
            if (scene.moonPhase case final phase? when !compact)
              Align(
                alignment: const Alignment(0.78, -1),
                child: Padding(
                  padding: EdgeInsets.only(top: top + 92),
                  child: ListenableBuilder(
                    listenable: scroll ?? const AlwaysStoppedAnimation(0),
                    builder: (context, child) =>
                        Opacity(opacity: _light(scroll, place), child: child),
                    child: _SkyMoon(phase, scene.moonTilt, scene.look),
                  ),
                ),
              ),
            RepaintBoundary(
              child: CustomPaint(
                painter: _NearPainter(_seconds, scene, compact),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

double _light(SkyScroll? scroll, Place? place) =>
    1 - 0.88 * (scroll?.of(place) ?? 0);

class _SkyMoon extends StatelessWidget {
  const _SkyMoon(this.phase, this.tilt, this.look);
  final double phase;
  final double tilt;
  final SkyLook look;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: Opacity(
      opacity: look == SkyLook.night ? 1 : 0.5,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: [BoxShadow(color: Color(0x2EC9D2FF), blurRadius: 44)],
        ),
        child: MoonDisc(phase, tilt: tilt, size: 58),
      ),
    ),
  );
}

class _GlowPainter extends CustomPainter {
  _GlowPainter(this.look, this.compact, this.scroll, this.place)
    : super(repaint: scroll);
  final SkyLook look;
  final bool compact;
  final SkyScroll? scroll;
  final Place? place;

  @override
  void paint(Canvas canvas, Size size) {
    void glow(double x, double y, double w, double h, Color color) {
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

    switch (look) {
      case SkyLook.sunny:
        glow(262, 40, 240, 220, const Color(0x8CFFE9A8));
        if (compact) return;
        final sun = Offset(size.width * 382 / 393, 148);
        canvas.drawCircle(
          sun,
          62,
          Paint()
            ..color = Colors.black.withValues(alpha: _light(scroll, place))
            ..shader = const RadialGradient(
              colors: [Color(0xF2FFF3CC), Color(0xF2FFF3CC), Color(0x00FFF3CC)],
              stops: [0, 0.68, 1],
            ).createShader(Rect.fromCircle(center: sun, radius: 62)),
        );
      case SkyLook.dawn:
        glow(
          30,
          compact ? size.height * 0.4 : size.height * 0.73,
          340,
          compact ? 90 : 240,
          const Color(0x57FFC98A),
        );
      case SkyLook.cloudy:
        glow(170, 60, 340, 150, const Color(0x2ED3DEEC));
      case SkyLook.rain || SkyLook.cloudyNight || SkyLook.night:
        glow(170, 80, 340, 150, const Color(0x1F8B9BBD));
    }
  }

  @override
  bool shouldRepaint(_GlowPainter old) =>
      old.look != look || old.compact != compact || old.place != place;
}

class _FarPainter extends CustomPainter {
  _FarPainter(this.seconds, this.look, this.compact, this.scroll, this.place)
    : super(repaint: seconds);

  final ValueNotifier<double> seconds;
  final SkyLook look;
  final bool compact;
  final SkyScroll? scroll;
  final Place? place;

  @override
  void paint(Canvas canvas, Size size) {
    if (look == SkyLook.night) _stars(canvas, size);
    if (look == SkyLook.sunny && !compact) _sunshine(canvas, size);
  }

  void _stars(Canvas canvas, Size size) {
    final random = math.Random(7);
    final height = math.min(size.height, 460.0);
    final count = (size.width / 393 * (compact ? 26 : 70)).round();
    final paint = Paint();
    for (var i = 0; i < count; i++) {
      final at = Offset(
        random.nextDouble() * size.width,
        random.nextDouble() * height,
      );
      final radius = 0.6 + random.nextDouble() * 0.9;
      final light = 0.35 + random.nextDouble() * 0.5;
      final speed = 0.6 + random.nextDouble() * 1.8;
      final low = compact ? 1.0 : 1 - at.dy / height * 0.7;
      final twinkle = 0.72 + 0.28 * math.sin(seconds.value * speed + i * 2.4);
      paint.color = Colors.white.withValues(alpha: light * low * twinkle);
      canvas.drawCircle(at, radius, paint);
    }
    if (!compact) _shootingStar(canvas, size);
  }

  void _shootingStar(Canvas canvas, Size size) {
    const every = 17.0, lasts = 0.8;
    final part = (seconds.value % every) / lasts;
    if (part >= 1) return;
    final random = math.Random((seconds.value / every).floor());
    final from = Offset(
      size.width * (0.1 + random.nextDouble() * 0.6),
      60 + random.nextDouble() * 140,
    );
    const path = Offset(170, 78);
    final head = from + path * Curves.easeOut.transform(part);
    final tail = head - path * (0.42 * math.sin(part * math.pi));
    final light = math.sin(part * math.pi);
    canvas.drawLine(
      tail,
      head,
      Paint()
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round
        ..shader = LinearGradient(
          colors: [
            const Color(0x00FFFFFF),
            Colors.white.withValues(alpha: 0.9 * light),
          ],
        ).createShader(Rect.fromPoints(tail, head).inflate(0.5)),
    );
  }

  void _sunshine(Canvas canvas, Size size) {
    final sun = Offset(size.width * 382 / 393, 148);
    for (var i = 0; i < 2; i++) {
      final radius = 150 + i * 90 + 12 * math.sin(seconds.value * 0.5 + i * 2);
      canvas.drawCircle(
        sun,
        radius,
        Paint()
          ..color = Colors.black.withValues(alpha: _light(scroll, place))
          ..shader = const RadialGradient(
            colors: [Color(0x38FFF0C2), Color(0x00FFF0C2)],
          ).createShader(Rect.fromCircle(center: sun, radius: radius)),
      );
    }
  }

  @override
  bool shouldRepaint(_FarPainter old) =>
      old.look != look || old.compact != compact || old.place != place;
}

class _NearPainter extends CustomPainter {
  _NearPainter(this.seconds, this.scene, this.compact)
    : super(repaint: Listenable.merge([seconds, SkyArt.instance]));

  final ValueNotifier<double> seconds;
  final SkyScene scene;
  final bool compact;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    _clouds(canvas, size);
    if (scene.kind == SkyKind.storm) _lightning(canvas, size);
    switch (scene.kind) {
      case SkyKind.rain || SkyKind.storm:
        _rain(canvas, size);
      case SkyKind.snow:
        _snow(canvas, size);
      case _:
    }
  }

  void _clouds(Canvas canvas, Size size) {
    final shader = SkyArt.instance.cloudShader;
    if (shader == null) return;
    final amount = switch (scene.kind) {
      SkyKind.clear => 0.22,
      SkyKind.partly => 0.8,
      _ => 1.0,
    };
    final color = switch (scene.look) {
      SkyLook.sunny => const Color(0xA6FFFFFF),
      SkyLook.cloudy => const Color(0x99E9EFF7),
      SkyLook.rain => const Color(0x73B7C5DB),
      SkyLook.dawn => const Color(0x8CFFDCC8),
      SkyLook.night => const Color(0x59A5B0DC),
      SkyLook.cloudyNight => const Color(0x66A3B1CC),
    };
    final paint = Paint()..shader = shader;
    void layer(double width, double speed, double top, double part) {
      final scale = width / 1024;
      final shift = (seconds.value * speed) % width - width;
      Color fade(double light) =>
          color.withValues(alpha: color.a * amount * part * light);
      final bands = compact
          ? const [(0.0, 1.0), (1.0, 1.0)]
          : const [(0.0, 1.0), (0.2, 1.0), (0.5, 0.65), (1.0, 0.25)];
      final corners = [
        for (final (part, _) in bands)
          for (final x in [0.0, size.width]) Offset(x, size.height * part),
      ];
      final vertices = ui.Vertices(
        VertexMode.triangleStrip,
        corners,
        textureCoordinates: [
          for (final corner in corners) (corner - Offset(shift, top)) / scale,
        ],
        colors: [
          for (final (_, light) in bands) ...[fade(light), fade(light)],
        ],
      );
      canvas.drawVertices(vertices, BlendMode.modulate, paint);
      vertices.dispose();
    }

    if (compact) return layer(560, 5, -90, 0.9);
    final wide = math.max(1.0, size.width / 700);
    layer(860 * wide, 5, -120, 0.75);
    layer(1340 * wide, 10, 40, 0.8);
  }

  void _lightning(Canvas canvas, Size size) {
    const every = 7.0;
    final turn = (seconds.value / every).floor();
    final start = math.Random(turn).nextDouble() * (every - 1);
    final part = seconds.value % every - start;
    if (part < 0 || part > 0.7) return;
    final light = part < 0.06 ? part / 0.06 : 1 - (part - 0.06) / 0.64;
    final center = Offset(
      size.width * math.Random(turn + 99).nextDouble(),
      compact ? 0 : 90,
    );
    final radius = compact ? size.width * 0.7 : 420.0;
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFDDE6FF).withValues(alpha: 0.34 * light * light),
            const Color(0x00DDE6FF),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: radius)),
    );
  }

  int _count(Size size, int full) =>
      (size.width * size.height / 393 / 852 * full).round().clamp(
        compact ? 14 : 0,
        260,
      );

  void _snow(Canvas canvas, Size size) {
    final random = math.Random(11);
    final height = size.height + 40;
    final paint = Paint()..color = const Color(0xB3FFFFFF);
    for (var i = 0; i < _count(size, 70); i++) {
      final x = random.nextDouble() * (size.width + 40);
      final start = random.nextDouble() * height;
      final depth = random.nextDouble();
      final y = (start + seconds.value * (30 + depth * 40)) % height - 20;
      final sway = math.sin(seconds.value * 0.8 + i) * 8;
      canvas.drawCircle(Offset(x + sway, y), 1 + depth * 1.6, paint);
    }
  }

  static const _rainColor = Color(0x42DCEBFF);

  void _rain(Canvas canvas, Size size) {
    final random = math.Random(11);
    final height = size.height + 40;
    final paint = Paint()
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < _count(size, 100); i++) {
      final x = random.nextDouble() * (size.width + 40);
      final start = random.nextDouble() * height;
      final depth = random.nextDouble();
      final y = (start + seconds.value * (420 + depth * 260)) % height - 20;
      final length = 10 + depth * 10;
      final fade = compact
          ? 0.8
          : 1 - 0.75 * ((y / size.height - 0.12) / 0.25).clamp(0, 1);
      paint.color = _rainColor.withValues(alpha: _rainColor.a * fade);
      final dx = x - (y / height) * 60 + 30;
      canvas.drawLine(
        Offset(dx, y),
        Offset(dx - length * 0.25, y + length),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_NearPainter old) =>
      old.scene != scene || old.compact != compact;
}
