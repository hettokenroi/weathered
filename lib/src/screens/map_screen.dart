import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../data/user_data.dart';
import '../data/weather_models.dart';
import '../state/providers.dart';
import '../theme.dart';
import '../utils/language.dart';
import '../utils/weather_text.dart';
import '../widgets/common.dart';
import '../widgets/forecast_layer.dart';
import '../widgets/icons.dart';
import '../widgets/land_layer.dart';
import '../widgets/weather_map.dart';
import '../widgets/zoom_route.dart';
import 'places_screen.dart';
import 'preview_screen.dart';

const _panelHeight = 176.0;

class MapScreen extends ConsumerStatefulWidget {
  const MapScreen({super.key, required this.center});
  final Place center;

  @override
  ConsumerState<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends ConsumerState<MapScreen>
    with SingleTickerProviderStateMixin {
  final _map = MapController();
  late final _forecast = MapForecast(ref.read(weatherApiProvider).more);
  late final Ticker _play = createTicker(_onPlay);
  Duration _played = Duration.zero;
  WeatherLayer _layer = WeatherLayer.rain;
  List<Place> _pins = const [];
  Timer? _settle;

  @override
  void initState() {
    super.initState();
    _pins = [widget.center];
  }

  @override
  void dispose() {
    _settle?.cancel();
    _play.dispose();
    _forecast.dispose();
    _map.dispose();
    super.dispose();
  }

  // Chờ bản đồ đứng yên rồi mới chọn điểm, để không gọi API liên tục.
  void _pickSoon() {
    _settle?.cancel();
    _settle = Timer(const Duration(milliseconds: 450), () {
      _forecast.cover(visibleArea(_map.camera));
      _pickPins();
    });
  }

  /// Chạy hết 24 giờ trong khoảng 11 giây rồi quay lại từ đầu.
  void _onPlay(Duration elapsed) {
    final step = (elapsed - _played).inMicroseconds / 1e6;
    _played = elapsed;
    final next = _forecast.hour + step * 2.2;
    _forecast.hour = next >= _forecast.last ? 0 : next;
  }

  void _togglePlay() {
    setState(() {
      if (_play.isActive) {
        _play.stop();
      } else {
        _played = Duration.zero;
        _play.start();
      }
    });
  }

  void _choose(double hour) {
    if (_play.isActive) setState(_play.stop);
    if (hour.round() != _forecast.hour.round()) {
      HapticFeedback.selectionClick();
    }
    _forecast.hour = hour;
  }

  Future<void> _pickPins() async {
    final index = await ref.read(placeIndexProvider.future);
    if (!mounted) return;
    final camera = _map.camera;
    // Chừa chỗ cho các nút, chú giải và thanh chọn lớp.
    final padding = MediaQuery.paddingOf(context);
    final area = Rect.fromLTRB(
      56,
      padding.top + 70,
      camera.size.width - 56,
      camera.size.height - padding.bottom - _panelHeight - 40,
    );
    final legend = Rect.fromLTWH(0, 0, 140, padding.top + 215);
    final buttons = Rect.fromLTWH(
      camera.size.width - 90,
      0,
      90,
      padding.top + 125,
    );
    final spots = <(Place, Offset)>[];
    final user = ref.read(userProvider);

    void consider(Place place, {bool always = false}) {
      final spot = camera.latLngToScreenOffset(LatLng(place.lat, place.lon));
      if (!always &&
          (!area.contains(spot) ||
              legend.contains(spot) ||
              buttons.contains(spot))) {
        return;
      }
      final crowded = spots.any(
        (other) =>
            (other.$2.dx - spot.dx).abs() < 92 &&
            (other.$2.dy - spot.dy).abs() < 58,
      );
      if (always && spots.every((other) => other.$1.key != place.key) ||
          !crowded) {
        spots.add((place, spot));
      }
    }

    consider(widget.center, always: true);
    for (final place in user.places) {
      consider(place);
    }
    for (final place in index.places) {
      if (spots.length >= 11) break;
      consider(place);
    }
    setState(() => _pins = [for (final (place, _) in spots) place]);
  }

  void _goHome() {
    final here = ref.read(currentPlaceProvider).valueOrNull ?? widget.center;
    _map.move(LatLng(here.lat, here.lon), 7);
    _pickSoon();
  }

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    return Scaffold(
      backgroundColor: AppColors.mapSea,
      body: Stack(
        children: [
          Positioned.fill(
            child: FlutterMap(
              mapController: _map,
              options: MapOptions(
                initialCenter: LatLng(widget.center.lat, widget.center.lon),
                initialZoom: 7,
                minZoom: 3,
                maxZoom: 10,
                backgroundColor: AppColors.mapSea,
                backgroundGridOptions: null,
                cameraConstraint: const CameraConstraint.containLatitude(),
                interactionOptions: const InteractionOptions(
                  flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                ),
                onMapReady: _pickSoon,
                onPositionChanged: (_, _) => _pickSoon(),
              ),
              children: [
                const LandLayer(),
                ForecastLayer(forecast: _forecast, layer: _layer),
                MarkerLayer(
                  markers: [
                    for (final place in _pins.reversed)
                      Marker(
                        point: LatLng(place.lat, place.lon),
                        width: 104,
                        height: 52,
                        // Điểm nằm ngay giữa nhãn nhiệt độ.
                        alignment: const Alignment(0, 0.42),
                        child: _Pin(
                          place: place,
                          highlighted: place.key == widget.center.key,
                          onTap: () => _open(place),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          Positioned(
            top: padding.top + 10,
            left: 16,
            child: Material(
              color: AppColors.mapPanel,
              borderRadius: BorderRadius.circular(22),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => Navigator.of(context).pop(),
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                  child: Text(tr('Xong', 'Done'), style: AppText.button),
                ),
              ),
            ),
          ),
          Positioned(
            top: padding.top + 10,
            right: 16,
            child: Material(
              color: AppColors.mapPanel,
              borderRadius: BorderRadius.circular(22),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  RoundButton(
                    art: UiArt.locate,
                    label: tr('Về vị trí đang xem', 'Back to current place'),
                    size: 46,
                    iconSize: 21,
                    onPressed: _goHome,
                  ),
                  const SizedBox(width: 46, child: CardDivider()),
                  RoundButton(
                    art: UiArt.list,
                    label: tr('Danh sách thành phố', 'City list'),
                    size: 46,
                    iconSize: 21,
                    onPressed: () => Navigator.of(context).pushReplacement(
                      PlacesRoute(
                        zoom: ref.read(homeZoomProvider),
                        plain: true,
                        builder: (_) => const PlacesScreen(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            top: padding.top + 72,
            left: 16,
            child: IgnorePointer(child: _Legend(_layer, _forecast)),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              decoration: const BoxDecoration(
                color: Color(0xF5141C2B),
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              padding: EdgeInsets.fromLTRB(
                sideInset(context),
                16,
                sideInset(context),
                padding.bottom + 16,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 14,
                children: [
                  _Timeline(
                    forecast: _forecast,
                    playing: _play.isActive,
                    offset:
                        ref
                            .watch(weatherProvider(widget.center))
                            .valueOrNull
                            ?.report
                            .offset ??
                        DateTime.now().timeZoneOffset.inSeconds,
                    onPlay: _togglePlay,
                    onChanged: _choose,
                  ),
                  Segmented(
                    labels: [
                      for (final layer in WeatherLayer.values) layer.label,
                    ],
                    selected: _layer.index,
                    onChanged: (index) =>
                        setState(() => _layer = WeatherLayer.values[index]),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _open(Place place) {
    if (place.key == widget.center.key) {
      Navigator.of(context).pop();
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => PreviewScreen(place: place),
      ),
    );
  }
}

class _Pin extends ConsumerWidget {
  const _Pin({
    required this.place,
    required this.highlighted,
    required this.onTap,
  });

  final Place place;
  final bool highlighted;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final temp = ref.watch(pinTemperatureProvider(place)).valueOrNull;
    final units = ref.watch(unitsProvider);
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Semantics(
        button: true,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            spacing: 3,
            children: [
              Container(
                height: 30,
                constraints: const BoxConstraints(minWidth: 34),
                padding: const EdgeInsets.symmetric(horizontal: 10),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: highlighted
                      ? AppColors.textPrimary
                      : const Color(0xF52A3F57),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Text(
                  temp == null ? '–' : units.temp(temp),
                  style: AppText.smallBold.copyWith(
                    color: highlighted ? AppColors.textOnLight : null,
                  ),
                ),
              ),
              Text(
                place.label,
                maxLines: 1,
                style: AppText.caption.copyWith(
                  shadows: const [
                    Shadow(color: Color(0xCC0D1B28), blurRadius: 4),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Legend extends ConsumerWidget {
  const _Legend(this.layer, this.forecast);
  final WeatherLayer layer;
  final MapForecast forecast;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final units = ref.watch(unitsProvider);
    final levels = layer == WeatherLayer.temperature
        ? [for (final value in layer.levelValues) units.temp(value)]
        : layer.levels;
    return ListenableBuilder(
      listenable: forecast,
      builder: (context, _) => _panel(
        levels,
        forecast.grid == null || forecast.failed
            ? layer.colors
            // Đúng màu nhìn thấy khi phủ lên đất liền.
            : [
                for (final value in layer.levelValues)
                  Color.alphaBlend(layer.colorOf(value), AppColors.mapLand),
              ],
      ),
    );
  }

  Widget _panel(List<String> levels, List<Color> colors) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: AppColors.mapPanel,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 6,
      children: [
        Text(layer.legend, style: AppText.caption),
        IntrinsicHeight(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [
              Container(
                width: 6,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(3),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: colors,
                    stops: colors == layer.colors
                        ? null
                        : const [0.125, 0.375, 0.625, 0.875],
                  ),
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  for (final level in levels)
                    Text(level, style: AppText.caption),
                ],
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// Nút phát, giờ đang xem và thanh kéo qua 24 giờ tới.
class _Timeline extends StatelessWidget {
  const _Timeline({
    required this.forecast,
    required this.playing,
    required this.offset,
    required this.onPlay,
    required this.onChanged,
  });

  final MapForecast forecast;
  final bool playing;

  /// Số giây lệch giờ của nơi đang xem.
  final int offset;
  final VoidCallback onPlay;
  final ValueChanged<double> onChanged;

  DateTime _local(DateTime time) =>
      localTime(time.millisecondsSinceEpoch ~/ 1000, offset);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: forecast,
    builder: (context, _) {
      final time = forecast.time;
      if (time == null || forecast.failed) {
        return SizedBox(
          height: 44,
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              forecast.failed
                  ? tr(
                      'Chưa tải được dự báo, bản đồ đang hiện lúc này.',
                      'Couldn’t load the forecast. The map shows current '
                          'conditions.',
                    )
                  : tr('Đang tải dự báo', 'Loading the forecast'),
              style: AppText.small.secondary,
            ),
          ),
        );
      }
      final now = _local(clock());
      final shown = _local(time);
      final text = forecast.hour < 0.5
          ? tr('Bây giờ', 'Now')
          : '${_day(shown, now)}, ${hourText(shown.hour)}';
      return Row(
        spacing: 14,
        children: [
          RoundButton(
            art: playing ? UiArt.pause : UiArt.play,
            label: playing
                ? tr('Tạm dừng', 'Pause')
                : tr('Phát dự báo', 'Play the forecast'),
            size: 44,
            iconSize: 20,
            fill: AppColors.surfaceRaised,
            onPressed: onPlay,
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(text, style: AppText.smallBold),
                const SizedBox(height: 2),
                _Track(
                  value: forecast.hour,
                  last: forecast.last,
                  start: _local(forecast.grid!.times.first),
                  label: text,
                  onChanged: onChanged,
                ),
              ],
            ),
          ),
        ],
      );
    },
  );

  static String _day(DateTime day, DateTime now) => sameDay(day, now)
      ? tr('Hôm nay', 'Today')
      : sameDay(day, now.add(const Duration(days: 1)))
      ? tr('Ngày mai', 'Tomorrow')
      : weekday(day);
}

class _Track extends StatelessWidget {
  const _Track({
    required this.value,
    required this.last,
    required this.start,
    required this.label,
    required this.onChanged,
  });

  final double value;
  final int last;
  final DateTime start;
  final String label;
  final ValueChanged<double> onChanged;

  String _hourAt(double value) =>
      hourText(start.add(Duration(hours: value.round().clamp(0, last))).hour);

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      void pick(Offset at) => onChanged(
        ((at.dx - 8) / (box.maxWidth - 16) * last).clamp(0, last.toDouble()),
      );
      return Semantics(
        slider: true,
        label: tr('Giờ trên bản đồ', 'Map time'),
        value: label,
        increasedValue: _hourAt(value + 1),
        decreasedValue: _hourAt(value - 1),
        onIncrease: () => onChanged(math.min(value + 1, last.toDouble())),
        onDecrease: () => onChanged(math.max(value - 1, 0)),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (details) => pick(details.localPosition),
          onHorizontalDragUpdate: (details) => pick(details.localPosition),
          child: CustomPaint(
            size: Size(
              box.maxWidth,
              24 + MediaQuery.textScalerOf(context).scale(16),
            ),
            painter: _TrackPainter(
              value / last,
              last,
              start,
              MediaQuery.textScalerOf(context).scale(12),
            ),
          ),
        ),
      );
    },
  );
}

class _TrackPainter extends CustomPainter {
  const _TrackPainter(this.part, this.last, this.start, this.fontSize);
  final double part;
  final int last;
  final DateTime start;
  final double fontSize;

  @override
  void paint(Canvas canvas, Size size) {
    const y = 12.0;
    final width = size.width - 16;
    double x(double part) => 8 + part * width;
    Paint bar(Color color) => Paint()
      ..color = color
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(x(0), y),
      Offset(x(1), y),
      bar(const Color(0x33FFFFFF)),
    );
    canvas.drawLine(Offset(x(0), y), Offset(x(part), y), bar(AppColors.link));
    final labels = [
      for (var hour = 0; hour <= last; hour += 6)
        TextPainter(
          text: TextSpan(
            text: hourText(start.add(Duration(hours: hour)).hour),
            style: AppText.caption.tertiary.copyWith(
              fontFamily: 'Inter',
              fontSize: fontSize,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout(),
    ];
    double left(int index) {
      final text = labels[index];
      return (x(index * 6 / last) - text.width / 2).clamp(
        0.0,
        math.max(0, size.width - text.width),
      );
    }

    // Không đủ chỗ thì bỏ bớt một nửa số giờ, để chữ không đè lên nhau.
    final tight = [
      for (var i = 1; i < labels.length; i++)
        left(i) - left(i - 1) - labels[i - 1].width,
    ].any((gap) => gap < 6);
    for (final (index, text) in labels.indexed) {
      if (!tight || index.isEven) text.paint(canvas, Offset(left(index), 24));
      text.dispose();
    }
    canvas.drawCircle(
      Offset(x(part), y + 1),
      9,
      Paint()
        ..color = const Color(0x66000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
    );
    canvas.drawCircle(
      Offset(x(part), y),
      8,
      Paint()..color = AppColors.textPrimary,
    );
  }

  @override
  bool shouldRepaint(_TrackPainter old) =>
      old.part != part || old.start != start || old.fontSize != fontSize;
}
