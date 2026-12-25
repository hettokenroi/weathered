import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_map/flutter_map.dart';

import '../data/open_meteo.dart';
import '../data/weather_api.dart';
import 'motion.dart';
import 'weather_map.dart';

/// Dự báo từng giờ quanh vùng bản đồ đang xem, kèm giờ đang chọn.
class MapForecast extends ChangeNotifier {
  MapForecast(this._api);

  final OpenMeteo _api;

  ForecastGrid? grid;

  /// Lần tải gần nhất bị lỗi, bản đồ quay về lớp ảnh của OpenWeather.
  bool failed = false;

  /// Giờ đang xem tính từ lúc này, có thể nằm giữa hai giờ.
  double _hour = 0;
  double get hour => _hour;
  set hour(double value) {
    _hour = value.clamp(0, last.toDouble());
    notifyListeners();
  }

  int get last => (grid?.times.length ?? ForecastGrid.hourCount) - 1;

  /// Thời điểm đang xem.
  DateTime? get time {
    final grid = this.grid;
    return grid?.times.first.add(Duration(minutes: (_hour * 60).round()));
  }

  final _images = <(WeatherLayer, int), ui.Image>{};
  final _drawing = <(WeatherLayer, int)>{};
  int _turn = 0;
  bool _closed = false;
  DateTime? _waitUntil;

  /// Tải dự báo nếu vùng [view] chưa có. Tải rộng hơn vùng xem, để kéo bản đồ
  /// một chút không phải tải lại.
  Future<void> cover(GridArea view) async {
    final area = grid?.area;
    if (area != null &&
        area.contains(view) &&
        area.width < view.width * 4 &&
        !failed) {
      return;
    }
    final now = DateTime.now();
    if (_waitUntil?.isAfter(now) ?? false) return;
    final turn = ++_turn;
    try {
      final next = await _api.grid(_wider(view));
      if (turn != _turn || _closed) return;
      _clearImages();
      grid = next;
      failed = false;
      notifyListeners();
    } on WeatherFailure catch (failure) {
      if (turn != _turn || _closed) return;
      // Hết lượt hay mất mạng thì nghỉ một lúc rồi mới thử lại.
      _waitUntil = now.add(
        Duration(seconds: failure.kind == FailureKind.limit ? 120 : 8),
      );
      if (grid == null || !grid!.area.overlaps(view)) {
        failed = true;
        notifyListeners();
      }
    }
  }

  static GridArea _wider(GridArea view) {
    final side = view.width * 0.3;
    final wide = math.min(view.width + side * 2, 350.0);
    final center = (view.west + view.east) / 2;
    final top = GridArea.flat(view.north), bottom = GridArea.flat(view.south);
    final more = (top - bottom) * 0.2;
    return GridArea(
      north: math.min(GridArea.round(top + more), 84),
      south: math.max(GridArea.round(bottom - more), -84),
      west: center - wide / 2,
      east: center + wide / 2,
    );
  }

  /// Hình của một giờ, null khi còn đang vẽ.
  ui.Image? image(WeatherLayer layer, int hour) {
    final key = (layer, hour);
    final ready = _images[key];
    final grid = this.grid;
    if (ready != null || grid == null || !_drawing.add(key)) return ready;
    final turn = _turn;
    final (pixels, width, height) = drawGrid(grid, layer, hour);
    ui.decodeImageFromPixels(pixels, width, height, ui.PixelFormat.rgba8888, (
      image,
    ) {
      _drawing.remove(key);
      if (turn != _turn || _closed) return image.dispose();
      _images[key] = image;
      notifyListeners();
    });
    return null;
  }

  void _clearImages() {
    for (final image in _images.values) {
      image.dispose();
    }
    _images.clear();
    _drawing.clear();
  }

  @override
  void dispose() {
    _closed = true;
    _clearImages();
    super.dispose();
  }
}

/// Vẽ lưới số thành hình nhỏ, chỗ giữa các điểm được làm mượt.
(Uint8List, int, int) drawGrid(
  ForecastGrid grid,
  WeatherLayer layer,
  int hour,
) {
  const finer = 8;
  final rows = grid.area.rows, columns = grid.area.columns;
  final width = (columns - 1) * finer + 1, height = (rows - 1) * finer + 1;

  // Đường cong Catmull-Rom qua bốn điểm gần nhất, làm ngang rồi làm dọc.
  double curve(double a, double b, double c, double d, double t) =>
      b +
      0.5 *
          t *
          (c - a + t * (2 * a - 5 * b + 4 * c - d + t * (3 * (b - c) + d - a)));
  final across = Float64List(rows * width);
  for (var row = 0; row < rows; row++) {
    double at(int column) => grid.value(layer.field, hour, row, column);
    for (var x = 0; x < width; x++) {
      final i = x ~/ finer, t = x % finer / finer;
      across[row * width + x] = curve(
        at(i - 1),
        at(i),
        at(i + 1),
        at(i + 2),
        t,
      );
    }
  }
  final pixels = Uint8List(width * height * 4);
  for (var y = 0; y < height; y++) {
    final i = y ~/ finer, t = y % finer / finer;
    int line(int row) => row.clamp(0, rows - 1) * width;
    final a = line(i - 1), b = line(i), c = line(i + 1), d = line(i + 2);
    for (var x = 0; x < width; x++) {
      final color = layer.colorOf(
        curve(across[a + x], across[b + x], across[c + x], across[d + x], t),
      );
      // Mép vùng mờ dần, không để lộ cạnh thẳng khi kéo bản đồ ra ngoài.
      final edge = math.min(
        math.min(x, width - 1 - x),
        math.min(y, height - 1 - y),
      );
      final alpha = color.a * math.min(1, edge / 7);
      final p = (y * width + x) * 4;
      pixels[p] = (color.r * alpha * 255).round();
      pixels[p + 1] = (color.g * alpha * 255).round();
      pixels[p + 2] = (color.b * alpha * 255).round();
      pixels[p + 3] = (alpha * 255).round();
    }
  }
  return (pixels, width, height);
}

/// Lớp mưa, nhiệt độ, gió hoặc mây theo giờ đang chọn. Chưa có dự báo thì
/// hiện ảnh lúc này của OpenWeather.
class ForecastLayer extends StatelessWidget {
  const ForecastLayer({super.key, required this.forecast, required this.layer});
  final MapForecast forecast;
  final WeatherLayer layer;

  @override
  Widget build(BuildContext context) {
    final camera = MapCamera.of(context);
    return ListenableBuilder(
      listenable: forecast,
      builder: (context, _) {
        final ready = forecast.grid != null && !forecast.failed;
        return AnimatedSwitcher(
          duration: motion(context, 420),
          layoutBuilder: (current, previous) =>
              Stack(fit: StackFit.expand, children: [...previous, ?current]),
          child: ready
              ? IgnorePointer(
                  key: ValueKey(('dự báo', layer)),
                  child: CustomPaint(
                    size: camera.size,
                    painter: _GridPainter(forecast, layer, camera),
                  ),
                )
              : WeatherTiles(layer),
        );
      },
    );
  }
}

class _GridPainter extends CustomPainter {
  _GridPainter(this.forecast, this.layer, this.camera)
    : super(repaint: forecast);

  final MapForecast forecast;
  final WeatherLayer layer;
  final MapCamera camera;

  @override
  void paint(Canvas canvas, Size size) {
    final grid = forecast.grid;
    if (grid == null) return;
    final before = forecast.hour.floor();
    final after = math.min(before + 1, forecast.last);
    final part = forecast.hour - before;
    final a = forecast.image(layer, before);
    final b = part == 0 ? null : forecast.image(layer, after);
    final image = a ?? b;
    if (image == null) return;

    final world = 256 * math.pow(2, camera.zoom).toDouble();
    final origin = camera.pixelOrigin;
    double x(double lon) => (lon + 180) / 360 * world - origin.dx;
    double y(double lat) =>
        (0.5 - GridArea.flat(lat) / (2 * math.pi)) * world - origin.dy;
    final area = grid.area;
    final box = Rect.fromLTRB(
      x(area.west),
      y(area.north),
      x(area.east),
      y(area.south),
    );
    // Điểm ngoài cùng của lưới nằm ở giữa ô màu đầu tiên của hình.
    final cell = Size(
      box.width / (image.width - 1),
      box.height / (image.height - 1),
    );
    final target = Rect.fromLTRB(
      box.left - cell.width / 2,
      box.top - cell.height / 2,
      box.right + cell.width / 2,
      box.bottom + cell.height / 2,
    );
    void draw(ui.Image image, double opacity, [BlendMode? mode]) =>
        canvas.drawImageRect(
          image,
          Offset.zero & Size(image.width + 0.0, image.height + 0.0),
          target,
          Paint()
            ..filterQuality = FilterQuality.medium
            ..color = Color.fromRGBO(0, 0, 0, opacity)
            ..blendMode = mode ?? BlendMode.srcOver,
        );
    canvas.clipRect(Offset.zero & size);
    if (a == null || b == null) return draw(image, 1);
    canvas.saveLayer(Offset.zero & size, Paint());
    draw(a, 1 - part);
    draw(b, part, BlendMode.plus);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_GridPainter old) =>
      old.camera != camera || old.layer != layer || old.forecast != forecast;
}

/// Vùng bản đồ đang thấy trên màn hình.
GridArea visibleArea(MapCamera camera) {
  final world = 256 * math.pow(2, camera.zoom).toDouble();
  final origin = camera.pixelOrigin;
  double lon(double x) => (origin.dx + x) / world * 360 - 180;
  double lat(double y) =>
      GridArea.round((0.5 - (origin.dy + y) / world) * 2 * math.pi);
  return GridArea(
    north: math.min(lat(0), 84),
    south: math.max(lat(camera.size.height), -84),
    west: lon(0),
    east: lon(camera.size.width),
  );
}
