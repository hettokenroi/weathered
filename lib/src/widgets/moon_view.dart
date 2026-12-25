import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../utils/weather_text.dart';

/// Ảnh mây và mặt trăng, tải một lần rồi dùng chung.
class SkyArt extends ChangeNotifier {
  SkyArt._() {
    _load('clouds').then((image) {
      cloudShader = ImageShader(
        image,
        TileMode.repeated,
        TileMode.repeated,
        Matrix4.identity().storage,
        filterQuality: FilterQuality.medium,
      );
      notifyListeners();
    }, onError: (_) {});
    _load('moon').then((image) {
      moon = image;
      notifyListeners();
    }, onError: (_) {});
  }

  static final instance = SkyArt._();

  /// Ảnh mây lặp lại được theo cả hai chiều.
  ImageShader? cloudShader;
  ui.Image? moon;

  static Future<ui.Image> _load(String name) async {
    final data = await rootBundle.load('assets/sky/$name.webp');
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
    return (await codec.getNextFrame()).image;
  }
}

/// Vẽ mặt trăng vào [box], phần tối gần như trong suốt.
void paintMoon(
  Canvas canvas,
  Rect box,
  ui.Image? image, {
  required double phase,
  double tilt = 0,
  double opacity = 1,
}) {
  final radius = box.width / 2;
  canvas.saveLayer(
    box.inflate(2),
    Paint()..color = Colors.black.withValues(alpha: opacity),
  );
  if (image == null) {
    canvas.drawCircle(
      box.center,
      radius,
      Paint()..color = const Color(0xFFC9CCD6),
    );
  } else {
    canvas.drawImageRect(
      image,
      Offset.zero & Size(image.width.toDouble(), image.height.toDouble()),
      box,
      Paint()..filterQuality = FilterQuality.medium,
    );
  }
  canvas.translate(box.center.dx, box.center.dy);
  canvas.rotate(tilt);
  // Nửa đầu tháng tối bên trái, nửa cuối tháng tối bên phải.
  final waxing = phase <= 0.5;
  final side = waxing ? -1.0 : 1.0;
  final edge = math.cos(phase * 2 * math.pi) * radius * -side;
  final far = radius * 1.2;
  final shade = Path()..moveTo(0, -far);
  shade.lineTo(side * far, -far);
  shade.lineTo(side * far, far);
  shade.lineTo(0, far);
  for (var i = 48; i >= 0; i--) {
    final angle = i / 48 * math.pi;
    shade.lineTo(math.sin(angle) * edge, -math.cos(angle) * radius);
  }
  canvas.drawPath(
    shade..close(),
    Paint()
      ..color = const Color(0xF0000000)
      ..blendMode = BlendMode.dstOut
      // Ranh giới sáng tối trên mặt trăng thật cũng nhoè.
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, radius * 0.045),
  );
  canvas.restore();
}

class MoonDisc extends StatelessWidget {
  const MoonDisc(this.phase, {super.key, this.tilt = 0, this.size = 72});

  final double phase;
  final double tilt;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    label: moonName(phase),
    child: CustomPaint(
      size: Size.square(size),
      painter: _MoonPainter(phase, tilt),
    ),
  );
}

class _MoonPainter extends CustomPainter {
  _MoonPainter(this.phase, this.tilt) : super(repaint: SkyArt.instance);
  final double phase;
  final double tilt;

  @override
  void paint(Canvas canvas, Size size) => paintMoon(
    canvas,
    Offset.zero & size,
    SkyArt.instance.moon,
    phase: phase,
    tilt: tilt,
  );

  @override
  bool shouldRepaint(_MoonPainter old) =>
      old.phase != phase || old.tilt != tilt;
}
