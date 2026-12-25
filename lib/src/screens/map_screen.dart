import 'dart:async';

import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../data/user_data.dart';
import '../state/providers.dart';
import '../theme.dart';
import '../utils/language.dart';
import '../widgets/common.dart';
import '../widgets/icons.dart';
import '../widgets/land_layer.dart';
import '../widgets/weather_map.dart';
import 'places_screen.dart';
import 'preview_screen.dart';

const _panelHeight = 98.0;

class MapScreen extends ConsumerStatefulWidget {
  const MapScreen({super.key, required this.center});
  final Place center;

  @override
  ConsumerState<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends ConsumerState<MapScreen> {
  final _map = MapController();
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
    _map.dispose();
    super.dispose();
  }

  // Chờ bản đồ đứng yên rồi mới chọn điểm, để không gọi API liên tục.
  void _pickSoon() {
    _settle?.cancel();
    _settle = Timer(const Duration(milliseconds: 450), _pickPins);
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
                WeatherTiles(_layer),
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
                      MaterialPageRoute<void>(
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
            child: IgnorePointer(child: _Legend(_layer)),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              color: const Color(0xF5141C2B),
              constraints: const BoxConstraints(minHeight: _panelHeight),
              padding: EdgeInsets.fromLTRB(
                sideInset(context),
                16,
                sideInset(context),
                padding.bottom + 16,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 10,
                children: [
                  Text(
                    tr('Xem trên bản đồ', 'Show on map'),
                    style: AppText.smallBold,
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
  const _Legend(this.layer);
  final WeatherLayer layer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final units = ref.watch(unitsProvider);
    final levels = layer == WeatherLayer.temperature
        ? [
            for (final value in const [30.0, 20.0, 10.0, 0.0])
              units.temp(value),
          ]
        : layer.levels;
    return Container(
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
                      colors: layer.colors,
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
}
