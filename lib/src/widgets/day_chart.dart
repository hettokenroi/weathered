import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import '../utils/weather_text.dart';
import 'motion.dart';

/// Biểu đồ một ngày. Chạm hoặc kéo để xem từng giờ. Đổi ngày hay đổi loại số
/// liệu thì đường cũ biến dần thành đường mới.
class DayChart extends StatefulWidget {
  const DayChart({
    super.key,
    required this.points,
    required this.ticks,
    required this.tickLabel,
    required this.colorAt,
    required this.selected,
    required this.onSelected,
    this.second = const [],
    this.bandLow = const [],
    this.bandHigh = const [],
    this.bars = false,
    this.now,
    this.head,
    this.span = 24,
    this.labels,
  });

  final List<DayPoint> points;

  /// Đường phụ vẽ nhạt hơn, ví dụ gió giật.
  final List<DayPoint> second;

  /// Vùng thường gặp vẽ mờ phía sau.
  final List<DayPoint> bandLow;
  final List<DayPoint> bandHigh;

  /// Vẽ cột thay cho đường, dùng cho lượng mưa.
  final bool bars;

  /// Các vạch ngang từ thấp đến cao.
  final List<double> ticks;
  final String Function(double value) tickLabel;
  final Color Function(double value) colorAt;

  /// Giờ hiện tại, phần trước đó vẽ mờ đi.
  final double? now;

  /// Hàng nhỏ phía trên, chia đều theo giờ.
  final List<Widget>? head;

  /// Bề ngang của biểu đồ, thường là 24 giờ.
  final double span;
  final List<String>? labels;

  /// Chỗ đang chạm, null thì đánh dấu lúc này hoặc điểm cao nhất.
  final double? selected;
  final ValueChanged<double?> onSelected;

  @override
  State<DayChart> createState() => _DayChartState();
}

class _DayChartState extends State<DayChart>
    with SingleTickerProviderStateMixin {
  static const _height = 190.0;

  late final _run = AnimationController(vsync: this);
  late _Shape _from = _Shape.of(widget).flat();
  late _Shape _to = _Shape.of(widget);
  int? _lastHour;

  _Shape get _shown => _Shape.lerp(_from, _to, smoothOut.transform(_run.value));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_run.isCompleted || _run.isAnimating) return;
    _run
      ..duration = motion(context, 620)
      ..forward();
  }

  @override
  void didUpdateWidget(DayChart old) {
    super.didUpdateWidget(old);
    if (_sameData(old, widget)) return;
    _from = _shown;
    _to = _Shape.of(widget);
    _run
      ..duration = motion(context, 420)
      ..forward(from: 0);
  }

  static bool _sameData(DayChart a, DayChart b) {
    bool same(List<DayPoint> a, List<DayPoint> b) {
      if (a.length != b.length) return false;
      for (var i = 0; i < a.length; i++) {
        if (a[i].hour != b[i].hour || a[i].value != b[i].value) return false;
      }
      return true;
    }

    return a.bars == b.bars &&
        a.ticks.first == b.ticks.first &&
        a.ticks.last == b.ticks.last &&
        same(a.points, b.points) &&
        same(a.second, b.second) &&
        same(a.bandLow, b.bandLow) &&
        same(a.bandHigh, b.bandHigh);
  }

  @override
  void dispose() {
    _run.dispose();
    super.dispose();
  }

  void _pick(double part) {
    final at = (part * widget.span).clamp(0.0, widget.span);
    // Rung nhẹ mỗi khi ngón tay đi qua một giờ.
    if (at.round() != _lastHour) {
      _lastHour = at.round();
      HapticFeedback.selectionClick();
    }
    widget.onSelected(at);
  }

  void _release() {
    _lastHour = null;
    widget.onSelected(null);
  }

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final axis = 43 * scale;
    final labels =
        widget.labels ??
        [
          for (final hour in const [0, 6, 12, 18]) hourText(hour),
        ];
    return LayoutBuilder(
      builder: (context, box) {
        final width = box.maxWidth - axis;
        final low = widget.ticks.first, high = widget.ticks.last;
        double y(double value) =>
            8 + (high - value) / math.max(high - low, 0.001) * (_height - 16);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            if (widget.head case final head?)
              SizedBox(
                width: width,
                height: 26 * scale,
                child: Row(
                  children: [
                    for (final child in head)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: Center(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: child,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            SizedBox(
              height: _height,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    left: 0,
                    top: 0,
                    width: width,
                    height: _height,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTapDown: (details) =>
                          _pick(details.localPosition.dx / width),
                      onHorizontalDragStart: (details) =>
                          _pick(details.localPosition.dx / width),
                      onHorizontalDragUpdate: (details) =>
                          _pick(details.localPosition.dx / width),
                      onHorizontalDragEnd: (_) => _release(),
                      onHorizontalDragCancel: _release,
                      child: RepaintBoundary(
                        child: AnimatedBuilder(
                          animation: _run,
                          builder: (context, _) => CustomPaint(
                            size: Size(width, _height),
                            painter: _ChartPainter(widget, _shown),
                          ),
                        ),
                      ),
                    ),
                  ),
                  for (final tick in widget.ticks)
                    Positioned(
                      left: width + 8,
                      top: y(tick) - 8 * scale,
                      child: Text(
                        widget.tickLabel(tick),
                        style: AppText.caption.tertiary,
                      ),
                    ),
                ],
              ),
            ),
            SizedBox(
              width: width,
              child: Row(
                children: [
                  for (final label in labels)
                    Expanded(
                      child: Text(
                        label,
                        maxLines: 1,
                        style: AppText.caption.tertiary,
                      ),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Giá trị ở một giờ bất kỳ trên đường cong mềm đi qua mọi điểm, không vọt
/// quá đỉnh hay đáy.
double valueAt(List<DayPoint> points, double hour) {
  if (points.length == 1 || hour <= points.first.hour) {
    return points.first.value;
  }
  if (hour >= points.last.hour) return points.last.value;
  final i = points.lastIndexWhere((point) => point.hour <= hour);
  final a = points[i], b = points[i + 1];
  double slope(int i) =>
      (points[i + 1].value - points[i].value) /
      math.max(points[i + 1].hour - points[i].hour, 0.01);
  double tangent(int i) {
    if (i == 0) return slope(0);
    if (i == points.length - 1) return slope(i - 1);
    final before = slope(i - 1), after = slope(i);
    return before * after <= 0 ? 0 : 2 * before * after / (before + after);
  }

  final gap = b.hour - a.hour;
  final t = (hour - a.hour) / math.max(gap, 0.01);
  final t2 = t * t, t3 = t2 * t;
  return (2 * t3 - 3 * t2 + 1) * a.value +
      (t3 - 2 * t2 + t) * gap * tangent(i) +
      (3 * t2 - 2 * t3) * b.value +
      (t3 - t2) * gap * tangent(i + 1);
}

/// Hình của biểu đồ, mọi số đã đổi về khoảng 0 đến 1 để trộn hai hình được.
class _Shape {
  const _Shape(
    this.start,
    this.end,
    this.main,
    this.second,
    this.low,
    this.high,
    this.bars,
  );

  factory _Shape.of(DayChart chart) {
    final low = chart.ticks.first;
    final size = math.max(chart.ticks.last - low, 0.001);
    List<double>? line(List<DayPoint> points) => points.length < 2
        ? null
        : [
            for (var i = 0; i <= _steps; i++)
              (valueAt(
                        points,
                        points.first.hour +
                            (points.last.hour - points.first.hour) * i / _steps,
                      ) -
                      low) /
                  size,
          ];
    final points = chart.points;
    final main = line(points);
    return _Shape(
      points.isEmpty ? 0 : points.first.hour / chart.span,
      points.isEmpty ? 1 : points.last.hour / chart.span,
      chart.bars ? null : main,
      line(chart.second),
      line(chart.bandLow),
      line(chart.bandHigh),
      !chart.bars
          ? null
          : [
              for (var hour = 0; hour < 24; hour++)
                (points
                            .where((point) => point.hour == hour)
                            .firstOrNull
                            ?.value ??
                        0) /
                    size,
            ],
    );
  }

  static const _steps = 96;

  final double start;
  final double end;
  final List<double>? main;
  final List<double>? second;
  final List<double>? low;
  final List<double>? high;
  final List<double>? bars;

  /// Cùng hình nhưng nằm sát đáy, để lần đầu hiện ra thì mọc lên.
  _Shape flat() {
    List<double>? zero(List<double>? line) =>
        line == null ? null : List.filled(line.length, 0);
    return _Shape(
      start,
      end,
      zero(main),
      zero(second),
      zero(low),
      zero(high),
      zero(bars),
    );
  }

  static _Shape lerp(_Shape a, _Shape b, double t) {
    if (t >= 1) return b;
    List<double>? mix(List<double>? from, List<double>? to) => to == null
        ? null
        : [
            for (var i = 0; i < to.length; i++)
              lerpDouble(from?[i] ?? 0, to[i], t)!,
          ];
    return _Shape(
      lerpDouble(a.start, b.start, t)!,
      lerpDouble(a.end, b.end, t)!,
      mix(a.main, b.main),
      mix(a.second ?? a.main, b.second),
      mix(a.low, b.low),
      mix(a.high, b.high),
      mix(a.bars, b.bars),
    );
  }
}

class _ChartPainter extends CustomPainter {
  const _ChartPainter(this.chart, this.shape);
  final DayChart chart;
  final _Shape shape;

  @override
  void paint(Canvas canvas, Size size) {
    double y(double part) => 8 + (1 - part) * (size.height - 16);
    final low = chart.ticks.first, high = chart.ticks.last;
    final range = math.max(high - low, 0.001);

    final grid = Paint()
      ..color = const Color(0x24FFFFFF)
      ..strokeWidth = 1;
    for (final tick in chart.ticks) {
      final at = y((tick - low) / range);
      canvas.drawLine(Offset(0, at), Offset(size.width, at), grid);
    }
    for (var i = 0; i <= 4; i++) {
      final x = i * size.width / 4;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }

    List<Offset> spots(List<double> line, [double? from, double? to]) {
      final start = (from ?? shape.start) * size.width;
      final end = (to ?? shape.end) * size.width;
      return [
        for (var i = 0; i < line.length; i++)
          Offset(start + (end - start) * i / (line.length - 1), y(line[i])),
      ];
    }

    if ((shape.low, shape.high) case (final low?, final high?)) {
      canvas.drawPath(
        Path()..addPolygon([
          ...spots(high, 0, 1),
          ...spots(low, 0, 1).reversed,
        ], true),
        Paint()..color = const Color(0x2EFFFFFF),
      );
    }

    final colors = [
      for (var i = 0; i <= 6; i++) chart.colorAt(high - range * i / 6),
    ];
    Shader shade(double opacity) => LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [for (final color in colors) color.withValues(alpha: opacity)],
      stops: [for (var i = 0; i <= 6; i++) i / 6],
    ).createShader(Rect.fromLTWH(0, 8, size.width, size.height - 16));

    if (shape.bars case final bars?) {
      final slot = size.width / 24;
      for (final (hour, value) in bars.indexed) {
        if (value <= 0) continue;
        final top = math.min(y(value.clamp(0, 1)), y(0) - 2);
        canvas.drawRRect(
          RRect.fromLTRBAndCorners(
            hour * slot + slot * 0.14,
            top,
            (hour + 1) * slot - slot * 0.14,
            y(0),
            topLeft: const Radius.circular(3),
            topRight: const Radius.circular(3),
          ),
          Paint()..shader = shade(1),
        );
      }
    }

    Paint stroke(double width) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    if (shape.second case final second?) {
      canvas.drawPath(
        Path()..addPolygon(spots(second), false),
        stroke(2.5)..shader = shade(0.55),
      );
    }
    if (shape.main case final main?) {
      final line = spots(main);
      canvas.drawPath(
        Path()..addPolygon([
          Offset(line.first.dx, size.height),
          ...line,
          Offset(line.last.dx, size.height),
        ], true),
        Paint()..shader = shade(0.36),
      );
      canvas.drawPath(
        Path()..addPolygon(line, false),
        stroke(4)..shader = shade(1),
      );
    }

    // Giờ đã qua mờ đi, để thấy ngay lúc này đang ở đâu.
    if (chart.now case final now?) {
      canvas.drawRect(
        Rect.fromLTRB(0, 0, now / chart.span * size.width, size.height),
        Paint()..color = AppColors.surfaceGroup.withValues(alpha: 0.55),
      );
    }

    if (chart.points.isEmpty) return;
    final picked = chart.selected;
    final x = (picked ?? chart.now ?? _peak()) / chart.span * size.width;
    if (picked != null || chart.now != null) {
      canvas.drawLine(
        Offset(x, 0),
        Offset(x, size.height),
        Paint()
          ..color = picked != null
              ? const Color(0xCCFFFFFF)
              : const Color(0x66FFFFFF)
          ..strokeWidth = 1.5,
      );
    }
    final main = shape.main;
    if (main == null) return;
    final part = (x / size.width - shape.start) / (shape.end - shape.start);
    final step = part.clamp(0.0, 1.0) * (main.length - 1);
    final i = math.min(step.floor(), main.length - 2);
    final mark = Offset(
      x.clamp(shape.start * size.width, shape.end * size.width),
      y(lerpDouble(main[i], main[i + 1], step - i)!),
    );
    canvas.drawCircle(mark, 7.5, Paint()..color = AppColors.surfaceGroup);
    canvas.drawCircle(mark, 5, Paint()..color = AppColors.textPrimary);
  }

  double _peak() =>
      chart.points.reduce((a, b) => b.value > a.value ? b : a).hour;

  @override
  bool shouldRepaint(_ChartPainter old) => true;
}
