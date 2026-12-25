import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_map/flutter_map.dart';

import '../theme.dart';

/// Hình đất liền của cả thế giới (Natural Earth, dùng tự do), nằm sẵn trong
/// app nên nền bản đồ không cần mạng hay khoá API.
///
/// Toạ độ trong tệp đã đổi sang Web Mercator ở mức phóng 0, cả thế giới là
/// một ô vuông 256 đơn vị.
class LandShapes {
  LandShapes._(this._shapes);

  final List<(Rect, Path)> _shapes;

  static Future<LandShapes>? _shared;
  static Future<LandShapes> load() => _shared ??= rootBundle
      .load('assets/data/land.bin')
      .then(LandShapes.parse);

  factory LandShapes.parse(ByteData data) {
    var at = 0;
    int next() {
      final value = data.getUint32(at, Endian.little);
      at += 4;
      return value;
    }

    final shapes = <(Rect, Path)>[];
    final count = next();
    for (var i = 0; i < count; i++) {
      final path = Path()..fillType = PathFillType.evenOdd;
      final rings = next();
      for (var r = 0; r < rings; r++) {
        final length = next();
        final points = List.generate(length, (p) {
          final offset = at + p * 8;
          return Offset(
            data.getFloat32(offset, Endian.little),
            data.getFloat32(offset + 4, Endian.little),
          );
        }, growable: false);
        at += length * 8;
        path.addPolygon(points, true);
      }
      shapes.add((path.getBounds(), path));
    }
    return LandShapes._(shapes);
  }
}

class LandLayer extends StatefulWidget {
  const LandLayer({super.key});

  @override
  State<LandLayer> createState() => _LandLayerState();
}

class _LandLayerState extends State<LandLayer> {
  LandShapes? _shapes;

  @override
  void initState() {
    super.initState();
    LandShapes.load().then((shapes) {
      if (mounted) setState(() => _shapes = shapes);
    });
  }

  @override
  Widget build(BuildContext context) {
    final camera = MapCamera.of(context);
    final shapes = _shapes;
    if (shapes == null) return const SizedBox.shrink();
    return CustomPaint(
      size: camera.size,
      painter: _LandPainter(
        shapes,
        camera.pixelOrigin,
        math.pow(2, camera.zoom).toDouble(),
      ),
    );
  }
}

class _LandPainter extends CustomPainter {
  const _LandPainter(this.shapes, this.origin, this.scale);

  final LandShapes shapes;
  final Offset origin;
  final double scale;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final fill = Paint()..color = AppColors.mapLand;
    final border = Paint()
      ..color = AppColors.mapBorder
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 1 / scale;
    // Vẽ thêm bản trái và phải để bản đồ liền mạch qua kinh tuyến 180.
    for (final shift in const [-256.0, 0.0, 256.0]) {
      final view = Rect.fromLTWH(
        origin.dx / scale - shift,
        origin.dy / scale,
        size.width / scale,
        size.height / scale,
      );
      if (view.right < 0 || view.left > 256) continue;
      canvas.save();
      canvas.translate(-origin.dx, -origin.dy);
      canvas.scale(scale);
      canvas.translate(shift, 0);
      for (final (bounds, path) in shapes._shapes) {
        if (!bounds.overlaps(view)) continue;
        canvas.drawPath(path, fill);
        canvas.drawPath(path, border);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_LandPainter old) =>
      old.origin != origin || old.scale != scale || old.shapes != shapes;
}
