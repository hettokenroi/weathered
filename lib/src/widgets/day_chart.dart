import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import '../utils/weather_text.dart';

/// Biểu đồ một ngày. Chạm hoặc kéo để xem từng giờ.
class DayChart extends StatelessWidget {
  const DayChart({
    super.key,
    required this.points,
    required this.min,
    required this.max,
    required this.ticks,
    required this.tickLabel,
    required this.colorAt,
    required this.selected,
    required this.onSelected,
  });

  final List<DayPoint> points;
  final double min;
  final double max;
  final List<double> ticks;
  final String Function(double value) tickLabel;
  final Color Function(double value) colorAt;

  /// Giờ đang chạm, null thì đánh dấu điểm cao nhất.
  final double? selected;
  final ValueChanged<double?> onSelected;

  static const _height = 190.0;

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final axis = 43 * scale;
    return LayoutBuilder(
      builder: (context, box) {
        final width = box.maxWidth - axis;
        void pick(Offset at) =>
            onSelected((at.dx / width * 24).clamp(0.0, 24.0));
        final geometry = _Geometry(Size(width, _height), min, max);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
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
                      onTapDown: (details) => pick(details.localPosition),
                      onHorizontalDragStart: (details) =>
                          pick(details.localPosition),
                      onHorizontalDragUpdate: (details) =>
                          pick(details.localPosition),
                      onHorizontalDragEnd: (_) => onSelected(null),
                      child: CustomPaint(
                        painter: _ChartPainter(this, geometry),
                      ),
                    ),
                  ),
                  for (final tick in ticks)
                    Positioned(
                      left: width + 8,
                      top: geometry.y(tick) - 8 * scale,
                      child: Text(
                        tickLabel(tick),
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
                  for (final hour in const [0, 6, 12, 18])
                    Expanded(
                      child: Text(
                        hourText(hour),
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

class _Geometry {
  const _Geometry(this.size, this.min, this.max);
  final Size size;
  final double min;
  final double max;

  double x(double hour) => hour / 24 * size.width;
  double y(double value) =>
      8 + (max - value) / math.max(max - min, 0.1) * (size.height - 16);
}

/// Giá trị ở một giờ bất kỳ, nối thẳng giữa hai điểm gần nhất.
double valueAt(List<DayPoint> points, double hour) {
  if (hour <= points.first.hour) return points.first.value;
  for (var i = 1; i < points.length; i++) {
    if (hour <= points[i].hour) {
      final a = points[i - 1], b = points[i];
      final part = (hour - a.hour) / math.max(b.hour - a.hour, 0.01);
      return a.value + (b.value - a.value) * part;
    }
  }
  return points.last.value;
}

class _ChartPainter extends CustomPainter {
  const _ChartPainter(this.chart, this.geometry);
  final DayChart chart;
  final _Geometry geometry;

  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()
      ..color = const Color(0x24FFFFFF)
      ..strokeWidth = 1;
    for (final tick in chart.ticks) {
      final y = geometry.y(tick);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    for (var i = 0; i <= 4; i++) {
      final x = i * size.width / 4;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }
    if (chart.points.length < 2) return;

    final spots = [
      for (final point in chart.points)
        Offset(geometry.x(point.hour), geometry.y(point.value)),
    ];
    final line = _smooth(spots);
    final area = Path.from(line)
      ..lineTo(spots.last.dx, size.height)
      ..lineTo(spots.first.dx, size.height)
      ..close();
    final colors = [
      for (var i = 0; i <= 6; i++)
        chart.colorAt(chart.max - (chart.max - chart.min) * i / 6),
    ];
    Shader shade(double opacity) => LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [for (final color in colors) color.withValues(alpha: opacity)],
      stops: [for (var i = 0; i <= 6; i++) i / 6],
    ).createShader(Rect.fromLTWH(0, 8, size.width, size.height - 16));

    canvas.drawPath(area, Paint()..shader = shade(0.42));
    canvas.drawPath(
      line,
      Paint()
        ..shader = shade(1)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    final picked = chart.selected?.clamp(
      chart.points.first.hour,
      chart.points.last.hour,
    );
    if (picked != null) {
      final x = geometry.x(picked);
      canvas.drawLine(
        Offset(x, 0),
        Offset(x, size.height),
        Paint()
          ..color = const Color(0x99FFFFFF)
          ..strokeWidth = 1.5,
      );
    }
    final peak = chart.points.reduce((a, b) => b.value > a.value ? b : a);
    final hour = picked ?? peak.hour;
    final mark = Offset(
      geometry.x(hour),
      geometry.y(valueAt(chart.points, hour)),
    );
    canvas.drawCircle(mark, 7.5, Paint()..color = AppColors.surfaceGroup);
    canvas.drawCircle(mark, 5, Paint()..color = AppColors.textPrimary);
  }

  /// Đường cong mềm đi qua mọi điểm và không vọt quá đỉnh hay đáy.
  Path _smooth(List<Offset> p) {
    final slopes = [
      for (var i = 0; i < p.length - 1; i++)
        (p[i + 1].dy - p[i].dy) / (p[i + 1].dx - p[i].dx),
    ];
    double tangent(int i) {
      if (i == 0) return slopes.first;
      if (i == p.length - 1) return slopes.last;
      final a = slopes[i - 1], b = slopes[i];
      return a * b <= 0 ? 0 : 2 * a * b / (a + b);
    }

    final path = Path()..moveTo(p.first.dx, p.first.dy);
    for (var i = 0; i < p.length - 1; i++) {
      final third = (p[i + 1].dx - p[i].dx) / 3;
      path.cubicTo(
        p[i].dx + third,
        p[i].dy + tangent(i) * third,
        p[i + 1].dx - third,
        p[i + 1].dy - tangent(i + 1) * third,
        p[i + 1].dx,
        p[i + 1].dy,
      );
    }
    return path;
  }

  @override
  bool shouldRepaint(_ChartPainter old) =>
      old.chart.points != chart.points ||
      old.chart.selected != chart.selected ||
      old.geometry.size != geometry.size;
}
